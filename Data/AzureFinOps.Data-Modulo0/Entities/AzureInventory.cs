namespace AzureFinOps.Data.Entities;

/// <summary>
/// Inventario Azure usado para correlacionar custo FOCUS com metadados de
/// Hybrid Benefit, SKU, memoria e CPU.
/// Mapeado para: cost.AzureInventory.
/// </summary>
public class AzureInventory
{
    public string ResourceId { get; set; } = string.Empty;
    public string? VmResourceId { get; set; }

    public string? SubscriptionId { get; set; }
    public string? SubscriptionName { get; set; }
    public string? ResourceGroup { get; set; }
    public string? ResourceName { get; set; }
    public string? ResourceType { get; set; }
    public string? Location { get; set; }
    public string? Sku { get; set; }
    public int? VCpuCount { get; set; }
    public int? MemoryGB { get; set; }
    public string? LicenseType { get; set; }
    public bool HybridBenefitEnabled { get; set; }
    public string? OperatingSystem { get; set; }
    public string? SqlEdition { get; set; }
    public string? SqlServiceTier { get; set; }
    public DateTime LastInventoryDateUtc { get; set; }
}