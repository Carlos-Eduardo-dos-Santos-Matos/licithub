using System.Collections.Concurrent;
using System.Runtime.CompilerServices;
using System.Threading.Channels;

namespace licithub_api_empresas.Disputa;

/// <summary>
/// Barramento em memória (pub/sub) baseado em Channels para empurrar atualizações
/// de lances, prorrogação e encerramento em tempo real via SSE e para o futuro Robô.
/// </summary>
public sealed class DisputaEventBus
{
    private readonly ConcurrentDictionary<long, ConcurrentDictionary<Guid, Channel<EventoSalaStreamDto>>> _assinantesPorSala = new();

    public void Publicar(long idSala, string tipoEvento)
    {
        if (!_assinantesPorSala.TryGetValue(idSala, out var inscritos) || inscritos.IsEmpty)
            return;

        var evento = new EventoSalaStreamDto(idSala, tipoEvento, DateTime.UtcNow);
        foreach (var canal in inscritos.Values)
        {
            canal.Writer.TryWrite(evento);
        }
    }

    public async IAsyncEnumerable<EventoSalaStreamDto> AssinarAsync(
        long idSala,
        [EnumeratorCancellation] CancellationToken ct)
    {
        var idAssinatura = Guid.NewGuid();
        var canal = Channel.CreateBounded<EventoSalaStreamDto>(new BoundedChannelOptions(64)
        {
            FullMode = BoundedChannelFullMode.DropOldest,
            SingleReader = true,
            SingleWriter = false
        });

        var grupo = _assinantesPorSala.GetOrAdd(idSala, _ => new ConcurrentDictionary<Guid, Channel<EventoSalaStreamDto>>());
        grupo[idAssinatura] = canal;

        try
        {
            await foreach (var item in canal.Reader.ReadAllAsync(ct))
            {
                yield return item;
            }
        }
        finally
        {
            if (_assinantesPorSala.TryGetValue(idSala, out var atual))
            {
                atual.TryRemove(idAssinatura, out _);
            }
            canal.Writer.TryComplete();
        }
    }
}
