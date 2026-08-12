namespace AzureFinOps.Application.Costs.Models;

public sealed record ChargebackCostDto(
    string? BillingPeriod,
    string? CostCenter,
    string? BillingCurrency,
    decimal BilledCost);