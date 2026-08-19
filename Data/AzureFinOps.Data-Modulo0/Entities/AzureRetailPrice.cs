namespace AzureFinOps.Data.Entities;

/// <summary>
/// Daily snapshot of Azure Retail Prices API rows used for AHB baseline estimation.
/// Mapped to: cost.AzureRetailPrice.
/// </summary>
public class AzureRetailPrice
{
    public long RetailPriceId { get; set; }

    public DateTime SnapshotDateUtc { get; set; }
    public DateTime? EffectiveStartDate { get; set; }

    public string CurrencyCode { get; set; } = "USD";
    public string? ServiceFamily { get; set; }
    public string? ServiceName { get; set; }
    public string? Type { get; set; }

    public string? ArmRegionName { get; set; }
    public string? ArmSkuName { get; set; }
    public string? ProductName { get; set; }
    public string? MeterName { get; set; }
    public string? UnitOfMeasure { get; set; }

    public decimal UnitPrice { get; set; }
    public decimal RetailPrice { get; set; }

    public bool IsPrimaryMeterRegion { get; set; }
}
