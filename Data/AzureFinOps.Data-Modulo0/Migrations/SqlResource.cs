using System.Reflection;

namespace AzureFinOps.Data.Migrations;

/// <summary>
/// Helper para ler scripts .sql embarcados como recurso no assembly.
/// Mantem as views/funcao/procedure em arquivos separados (facil code review),
/// mas garante que entrem nas migrations E no script exportado.
/// </summary>
internal static class SqlResource
{
    private static readonly Assembly Asm = typeof(SqlResource).Assembly;

    /// <param name="relativePath">
    /// Caminho relativo dentro de Sql/, ex.: "Programmability/usp_MergeStagingToFact.sql".
    /// </param>
    public static string Read(string relativePath)
    {
        // Recurso embarcado: AzureFinOps.Data.Sql.<pasta>.<arquivo>
        var resourceName = "AzureFinOps.Data.Sql." +
            relativePath.Replace('/', '.').Replace('\\', '.');

        using var stream = Asm.GetManifestResourceStream(resourceName)
            ?? throw new InvalidOperationException(
                $"Recurso SQL nao encontrado: {resourceName}. " +
                "Confirme que o .sql esta como <EmbeddedResource> no .csproj.");

        using var reader = new StreamReader(stream);
        return reader.ReadToEnd();
    }
}
