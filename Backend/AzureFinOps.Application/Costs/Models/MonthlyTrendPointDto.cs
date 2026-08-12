namespace AzureFinOps.Application.Costs.Models;

public sealed record MonthlyTrendPointDto(
    DateOnly MonthStart,
    decimal BilledCost,
    decimal EffectiveCost,
    decimal AverageBilledCost,
    bool IsForecast);