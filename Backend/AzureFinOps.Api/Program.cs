using System.Reflection;
using AzureFinOps.Infrastructure.DependencyInjection;
using AzureFinOps.Infrastructure.Security;
using Microsoft.AspNetCore.Authentication;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Server.IISIntegration;
using Microsoft.OpenApi.Models;

var builder = WebApplication.CreateBuilder(args);

// Production guard: the Azure app identity must come from Key Vault (no AZURE_* secrets in web.config) and SQL Server
// must use Integrated Security (app pool gMSA). Throws with the full list of problems; no-op outside Production.
ProductionSecurityValidator.EnsureValid(
    builder.Configuration,
    builder.Environment.EnvironmentName,
    Environment.GetEnvironmentVariable);

builder.WebHost.ConfigureKestrel(options => options.AddServerHeader = false);

builder.Services.AddControllers();
builder.Services.AddEndpointsApiExplorer();
builder.Services.AddProblemDetails();

builder.Services.Configure<ApiBehaviorOptions>(options =>
{
    options.SuppressMapClientErrors = false;
});

builder.Services
    .AddAuthentication(IISDefaults.AuthenticationScheme)
    .AddNegotiate();

builder.Services.AddAuthorization(options =>
{
    options.FallbackPolicy = new AuthorizationPolicyBuilder()
        .RequireAuthenticatedUser()
        .Build();
});

builder.Services.AddHealthChecks();
builder.Services.AddInfrastructure(builder.Configuration, builder.Environment.IsProduction());

builder.Services.AddSwaggerGen(options =>
{
    options.SwaggerDoc("v1", new OpenApiInfo
    {
        Title = "AzureFinOps Backend API",
        Version = "v1",
        Description = "REST API for Azure cost analytics over the cost schema views.",
    });

    var xmlFile = $"{Assembly.GetExecutingAssembly().GetName().Name}.xml";
    var xmlPath = Path.Combine(AppContext.BaseDirectory, xmlFile);
    if (File.Exists(xmlPath))
    {
        options.IncludeXmlComments(xmlPath);
    }
});

var app = builder.Build();

app.UseExceptionHandler();
if (!app.Environment.IsDevelopment())
{
    app.UseHsts();
}

app.UseHttpsRedirection();
app.UseDefaultFiles();
app.UseStaticFiles();

// Swagger UI and the OpenAPI document are only exposed in Development.
if (app.Environment.IsDevelopment())
{
    app.UseSwagger();
    app.UseSwaggerUI(options =>
    {
        options.SwaggerEndpoint("/swagger/v1/swagger.json", "AzureFinOps Backend API v1");
    });
}

app.UseAuthentication();
app.UseAuthorization();

app.MapHealthChecks("/healthz").AllowAnonymous();
app.MapControllers();

var spaEntryPoint = Path.Combine(app.Environment.WebRootPath ?? string.Empty, "index.html");
if (File.Exists(spaEntryPoint))
{
    app.MapWhen(
        context =>
            !context.Request.Path.StartsWithSegments("/api", StringComparison.OrdinalIgnoreCase)
            && !context.Request.Path.StartsWithSegments("/swagger", StringComparison.OrdinalIgnoreCase)
            && !context.Request.Path.StartsWithSegments("/healthz", StringComparison.OrdinalIgnoreCase)
            && !Path.HasExtension(context.Request.Path.Value),
        spa =>
        {
            spa.Run(async context =>
            {
                context.Response.ContentType = "text/html; charset=utf-8";
                await context.Response.SendFileAsync(spaEntryPoint);
            });
        });
}

app.Run();
