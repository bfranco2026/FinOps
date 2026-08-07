namespace AzureFinOps.Data.Entities;

/// <summary>
/// Controle de ingestao (idempotencia). Evita reprocessar o mesmo arquivo (blob)
/// duas vezes e registra o resultado de cada carga.
/// Mapeada para: cost.IngestionLog
/// </summary>
public class IngestionLog
{
    public long IngestionId { get; set; }

    /// <summary>Caminho do arquivo no container (unico).</summary>
    public string BlobPath { get; set; } = null!;

    /// <summary>runId presente no manifest.json.</summary>
    public string? ManifestRunId { get; set; }

    /// <summary>Periodo de faturamento AAAAMM.</summary>
    public string? BillingPeriod { get; set; }

    public long? RowsLoaded { get; set; }

    /// <summary>SHA-256 opcional para deduplicar arquivos.</summary>
    public byte[]? FileHash { get; set; }

    /// <summary>STARTED / DONE / ERROR.</summary>
    public string Status { get; set; } = "STARTED";

    public string? ErrorMessage { get; set; }

    public DateTime StartedAtUtc { get; set; }
    public DateTime? FinishedAtUtc { get; set; }
}
