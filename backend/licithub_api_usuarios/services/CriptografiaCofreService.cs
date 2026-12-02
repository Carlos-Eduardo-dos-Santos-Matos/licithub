using System.Security.Cryptography;
using System.Text;
using System.Text.Json;
using licithub_api_usuarios.Configuration;
using Microsoft.Extensions.Options;

namespace licithub_api_usuarios.Services;

public interface ICriptografiaCofreService
{
    short VersaoChaveAtual { get; }
    byte[] CifrarObjeto<T>(T dados, string cofreUuid, string nomeColuna);
    T DescifrarObjeto<T>(byte[] envelopeCifrado, string cofreUuid, string nomeColuna);
    string GerarBlindIndex(string valorNormalizado);
    string GerarHashSha256Hex(string texto);
    (string? ipMascarado, string? ipHmac) ProtegerIpOrigem(string? ipBruto);
    bool ValidarCpf(string? cpf);
    bool ValidarCnpj(string? cnpj);
    string NormalizarDocumento(string? doc);
}

public sealed class CriptografiaCofreService : ICriptografiaCofreService
{
    private const int TamanhoNonceBytes = 12; // 96 bits recomendados pelo NIST para AES-GCM
    private const int TamanhoTagBytes = 16;   // 128 bits de autenticação

    private static readonly JsonSerializerOptions JsonOpts = new()
    {
        PropertyNamingPolicy = JsonNamingPolicy.CamelCase,
        PropertyNameCaseInsensitive = true
    };

    private readonly byte[] _masterKey;
    private readonly byte[] _blindIndexKey;
    private readonly short _versaoChave;

    public CriptografiaCofreService(
        IOptions<CofreSecurityOptions> options,
        IHostEnvironment env,
        ILogger<CriptografiaCofreService> logger)
    {
        var cfg = options.Value;
        _versaoChave = cfg.KeyVersion <= 0 ? (short)1 : cfg.KeyVersion;

        var envMaster = Environment.GetEnvironmentVariable("LICITHUB_COFRE_MASTER_KEY");
        var envHmac = Environment.GetEnvironmentVariable("LICITHUB_COFRE_HMAC_KEY");

        var masterRaw = !string.IsNullOrWhiteSpace(envMaster) ? envMaster : cfg.MasterKeyBase64;
        var hmacRaw = !string.IsNullOrWhiteSpace(envHmac) ? envHmac : cfg.BlindIndexKeyBase64;

        if (string.IsNullOrWhiteSpace(masterRaw) || string.IsNullOrWhiteSpace(hmacRaw))
        {
            if (!env.IsDevelopment())
            {
                throw new InvalidOperationException(
                    "As chaves criptográficas do Cofre (LICITHUB_COFRE_MASTER_KEY e LICITHUB_COFRE_HMAC_KEY) são obrigatórias em Produção.");
            }

            logger.LogWarning(
                "CofreSecurity usando chaves determinísticas de desenvolvimento local. Defina LICITHUB_COFRE_MASTER_KEY e LICITHUB_COFRE_HMAC_KEY em produção.");
            _masterKey = SHA256.HashData("LicitHub_Dev_MasterKey_AES256GCM_2026!"u8);
            _blindIndexKey = SHA256.HashData("LicitHub_Dev_BlindIndex_HMACSHA256_2026!"u8);
            return;
        }

        _masterKey = DecodificarChave256Bits(masterRaw, "MasterKey");
        _blindIndexKey = DecodificarChave256Bits(hmacRaw, "BlindIndexKey");
    }

    public short VersaoChaveAtual => _versaoChave;

    public byte[] CifrarObjeto<T>(T dados, string cofreUuid, string nomeColuna)
    {
        var jsonBytes = JsonSerializer.SerializeToUtf8Bytes(dados, JsonOpts);
        var nonce = RandomNumberGenerator.GetBytes(TamanhoNonceBytes);
        var tag = new byte[TamanhoTagBytes];
        var ciphertext = new byte[jsonBytes.Length];
        var aad = ConstruirAad(cofreUuid, nomeColuna);

        using var aes = new AesGcm(_masterKey, TamanhoTagBytes);
        aes.Encrypt(nonce, jsonBytes, ciphertext, tag, aad);

        // Layout binário: [1B versão][12B nonce][16B tag][NB ciphertext]
        var envelope = new byte[1 + TamanhoNonceBytes + TamanhoTagBytes + ciphertext.Length];
        envelope[0] = (byte)(_versaoChave & 0xFF);
        Buffer.BlockCopy(nonce, 0, envelope, 1, TamanhoNonceBytes);
        Buffer.BlockCopy(tag, 0, envelope, 1 + TamanhoNonceBytes, TamanhoTagBytes);
        Buffer.BlockCopy(ciphertext, 0, envelope, 1 + TamanhoNonceBytes + TamanhoTagBytes, ciphertext.Length);
        return envelope;
    }

    public T DescifrarObjeto<T>(byte[] envelopeCifrado, string cofreUuid, string nomeColuna)
    {
        var tamanhoMinimo = 1 + TamanhoNonceBytes + TamanhoTagBytes;
        if (envelopeCifrado is null || envelopeCifrado.Length < tamanhoMinimo)
            throw new CryptographicException("Envelope criptográfico inválido ou corrompido.");

        var nonce = envelopeCifrado.AsSpan(1, TamanhoNonceBytes);
        var tag = envelopeCifrado.AsSpan(1 + TamanhoNonceBytes, TamanhoTagBytes);
        var ciphertext = envelopeCifrado.AsSpan(tamanhoMinimo);
        var plaintext = new byte[ciphertext.Length];
        var aad = ConstruirAad(cofreUuid, nomeColuna);

        using var aes = new AesGcm(_masterKey, TamanhoTagBytes);
        aes.Decrypt(nonce, ciphertext, tag, plaintext, aad);

        return JsonSerializer.Deserialize<T>(plaintext, JsonOpts)
               ?? throw new CryptographicException("Falha ao reconstruir dados protegidos do cofre.");
    }

    public string GerarBlindIndex(string valorNormalizado)
    {
        var bytes = Encoding.UTF8.GetBytes(valorNormalizado.Trim().ToUpperInvariant());
        var mac = HMACSHA256.HashData(_blindIndexKey, bytes);
        return Convert.ToHexString(mac);
    }

    public string GerarHashSha256Hex(string texto)
    {
        var hash = SHA256.HashData(Encoding.UTF8.GetBytes(texto ?? string.Empty));
        return Convert.ToHexString(hash);
    }

    public (string? ipMascarado, string? ipHmac) ProtegerIpOrigem(string? ipBruto)
    {
        if (string.IsNullOrWhiteSpace(ipBruto))
            return (null, null);

        var limpo = ipBruto.Trim();
        var hmac = GerarBlindIndex($"IP:{limpo}");

        // Minimização LGPD: mascara último octeto IPv4 ou sufixo IPv6
        string mascarado;
        if (limpo.Contains('.'))
        {
            var partes = limpo.Split('.');
            mascarado = partes.Length == 4
                ? $"{partes[0]}.{partes[1]}.{partes[2]}.0/24"
                : "***.***.***.***";
        }
        else if (limpo.Contains(':'))
        {
            var partes = limpo.Split(':', StringSplitOptions.RemoveEmptyEntries);
            mascarado = partes.Length >= 2 ? $"{partes[0]}:{partes[1]}::/48" : "::1";
        }
        else
        {
            mascarado = "***";
        }

        return (mascarado, hmac);
    }

    public string NormalizarDocumento(string? doc) =>
        new string((doc ?? string.Empty).Where(char.IsLetterOrDigit).ToArray()).ToUpperInvariant();

    public bool ValidarCpf(string? cpf)
    {
        var digitos = new string((cpf ?? string.Empty).Where(char.IsDigit).ToArray());
        if (digitos.Length != 11 || digitos.Distinct().Count() == 1)
            return false;

        int Soma(int tamanho, int pesoInicial)
        {
            var soma = 0;
            for (var i = 0; i < tamanho; i++)
                soma += (digitos[i] - '0') * (pesoInicial - i);
            var resto = (soma * 10) % 11;
            return resto == 10 ? 0 : resto;
        }

        var d1 = Soma(9, 10);
        var d2 = Soma(10, 11);
        return (digitos[9] - '0') == d1 && (digitos[10] - '0') == d2;
    }

    public bool ValidarCnpj(string? cnpj)
    {
        var limpo = NormalizarDocumento(cnpj);
        if (limpo.Length != 14 || limpo.Distinct().Count() == 1)
            return false;

        if (!char.IsDigit(limpo[12]) || !char.IsDigit(limpo[13]))
            return false;

        // Compatível com CNPJ numérico tradicional e CNPJ alfanumérico (IN RFB nº 2.229/2024: ASCII - 48)
        static int ValorChar(char c) => c - '0';

        int CalcularDigito(int tamanho, int[] pesos)
        {
            var soma = 0;
            for (var i = 0; i < tamanho; i++)
                soma += ValorChar(limpo[i]) * pesos[i];
            var resto = soma % 11;
            return resto < 2 ? 0 : 11 - resto;
        }

        int[] pesos1 = [5, 4, 3, 2, 9, 8, 7, 6, 5, 4, 3, 2];
        int[] pesos2 = [6, 5, 4, 3, 2, 9, 8, 7, 6, 5, 4, 3, 2];

        var d1 = CalcularDigito(12, pesos1);
        var d2 = CalcularDigito(13, pesos2);
        return (limpo[12] - '0') == d1 && (limpo[13] - '0') == d2;
    }

    private static byte[] ConstruirAad(string cofreUuid, string nomeColuna) =>
        Encoding.UTF8.GetBytes($"licithub-cofre:v1:{cofreUuid}:{nomeColuna}");

    private static byte[] DecodificarChave256Bits(string valor, string nome)
    {
        try
        {
            var bytes = Convert.FromBase64String(valor.Trim());
            if (bytes.Length == 32)
                return bytes;
        }
        catch
        {
            // Se não for Base64 válido de 32B, deriva 256 bits via SHA-256 se tiver entropia mínima
        }

        if (valor.Trim().Length < 32)
            throw new InvalidOperationException($"A chave {nome} deve ter 32 bytes em Base64 ou ao menos 32 caracteres.");

        return SHA256.HashData(Encoding.UTF8.GetBytes(valor.Trim()));
    }
}
