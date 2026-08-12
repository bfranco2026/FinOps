namespace AzureFinOps.Application.Costs.Models;

public sealed record TopVirtualMachineCostDto(
    string? ResourceId,
    string? ResourceName,
    string? ResourceGroup,
    string? SubscriptionName,
    string? BillingCurrency,
    decimal BilledCost);