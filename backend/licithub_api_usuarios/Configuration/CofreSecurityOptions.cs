namespace licithub_api_usuarios.Configuration;

public sealed class CofreSecurityOptions
{
    public const string SectionName = "CofreSecurity";

    /// <summary>
    /// Chave mestra de 256 bits (32 bytes em Base64) para AES-256-GCM.
    /// Pode ser sobrescrita pela variável de ambiente LICITHUB_COFRE_MASTER_KEY.
    /// </summary>
    public string MasterKeyBase64 { get; set; } = string.Empty;

    /// <summary>
    /// Chave secreta de 256 bits (32 bytes em Base64) para Blind Index (HMAC-SHA256).
    /// Pode ser sobrescrita pela variável de ambiente LICITHUB_COFRE_HMAC_KEY.
    /// </summary>
    public string BlindIndexKeyBase64 { get; set; } = string.Empty;

    public short KeyVersion { get; set; } = 1;

    public string VersaoTermoLgpd { get; set; } = "v1.0-2026";
}
