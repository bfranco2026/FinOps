using System.Text.Json;
using AzureFinOps.Application.VmCosts.Models;

namespace AzureFinOps.Infrastructure.VmCosts;

/// <summary>
/// Leitura das colunas JSON de cost.VmCostPeriodSummary gravadas pelo coletor.
/// JSON invalido nao derruba a tela: retorna lista vazia (sao metadados, nao custo).
/// </summary>
public static class VmCostSummaryJson
{
    private static readonly JsonSerializerOptions JsonOptions = new() { PropertyNameCaseInsensitive = true };

    /// <summary>SourceRunsJson: array de objetos { exportName, runId, runSubmittedUtc }.</summary>
    public static IReadOnlyList<VmCostSourceRunDto> ParseSourceRuns(string? json)
    {
        if (string.IsNullOrWhiteSpace(json))
        {
            return [];
        }

        try
        {
            using var document = JsonDocument.Parse(json);
            if (document.RootElement.ValueKind != JsonValueKind.Array)
            {
                return [];
            }

            var runs = new List<VmCostSourceRunDto>();
            foreach (var element in document.RootElement.EnumerateArray())
            {
                if (element.ValueKind != JsonValueKind.Object)
                {
                    continue;
                }

                runs.Add(new VmCostSourceRunDto(
                    ReadJsonText(element, "exportName"),
                    ReadJsonText(element, "runId"),
                    ReadJsonText(element, "runSubmittedUtc")));
            }

            return runs;
        }
        catch (JsonException)
        {
            return [];
        }
    }

    /// <summary>ReservationOrdersWithoutPurchaseJson: array de strings.</summary>
    public static IReadOnlyList<string> ParseStringArray(string? json)
    {
        if (string.IsNullOrWhiteSpace(json))
        {
            return [];
        }

        try
        {
            return JsonSerializer.Deserialize<List<string?>>(json, JsonOptions)?
                .Where(s => !string.IsNullOrWhiteSpace(s))
                .Select(s => s!)
                .ToList() ?? [];
        }
        catch (JsonException)
        {
            return [];
        }
    }

    private static string? ReadJsonText(JsonElement element, string name)
    {
        foreach (var property in element.EnumerateObject())
        {
            if (!property.Name.Equals(name, StringComparison.OrdinalIgnoreCase))
            {
                continue;
            }

            return property.Value.ValueKind switch
            {
                JsonValueKind.String => property.Value.GetString(),
                JsonValueKind.Null or JsonValueKind.Undefined => null,
                _ => property.Value.GetRawText(),
            };
        }

        return null;
    }
}
