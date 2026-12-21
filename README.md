# FinOps

Plataforma interna de custos Azure da SWM. Carrega os exports FOCUS do Cost Management, o inventário e as reservas
num banco SQL Server e os mostra em dashboards web: custo mensal e forecast, custo por categoria, Azure Hybrid Benefit,
reservas e custo por VM.

Produção: `https://finops.swmintl.com` (servidor `pir-app-iis01`, banco `FinOps` em `pir-sql-db01`).

## Repositório

| Pasta | Conteúdo |
|---|---|
| `Backend/` | API .NET 8 |
| `Frontend/` | Dashboards Angular |
| `Data/AzureFinOps.Data-Modulo0/` | Banco: modelo EF Core, migrations, views e procedures |
| `Data/AzureFinOps.Collect-Modulo1/` | Coletor Python (task diária) |
| `deploy/` | Instalação, atualização e scripts |
| `Docs/` | Documentação do projeto |

## Documentação

| Documento | Para quê |
|---|---|
| [Docs/Arquitetura.md](Docs/Arquitetura.md) | Visão geral, dashboards, segurança, roadmap |
| [Docs/Banco.md](Docs/Banco.md) | Schema `cost`, regra de carga, classificação, migrations |
| [Docs/Coletor.md](Docs/Coletor.md) | O que o coletor faz, variáveis, operação e recarga |
| [Docs/API.md](Docs/API.md) | Endpoints e execução local da API |
| [Docs/Frontend.md](Docs/Frontend.md) | Estrutura e padrões dos dashboards |
| [Docs/Metodologia_Custo_por_VM.md](Docs/Metodologia_Custo_por_VM.md) | Regras do dashboard VM Cost |
| [deploy/UPDATE_SUM.md](deploy/UPDATE_SUM.md) | **Atualizar produção** (só os comandos) |
| [deploy/UPDATE.md](deploy/UPDATE.md) | Atualização em detalhe, rollback e erros comuns |
| [deploy/DEPLOY.md](deploy/DEPLOY.md) | Instalação do zero |
| [deploy/FinOps Server.md](deploy/FinOps%20Server.md) | Diagrama do servidor |

## Rodar no PC

Requer .NET 8 SDK, Node.js 22 LTS, Python 3.10+ e um SQL Server de teste. Use um terminal **fora do VS Code** para o
`dotnet` (o terminal dele causa o erro `MSB4062`).

```powershell
dotnet test Backend\AzureFinOps.Backend.sln                                   # API
dotnet run --project Backend\AzureFinOps.Api\AzureFinOps.Api.csproj           # http://localhost:5134
cd Frontend; npm install; npm start                                           # http://localhost:4200
```

Detalhes em [Docs/API.md](Docs/API.md), [Docs/Frontend.md](Docs/Frontend.md) e [Docs/Coletor.md](Docs/Coletor.md).
