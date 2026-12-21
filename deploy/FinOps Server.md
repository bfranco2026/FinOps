# FinOps Server

Como as peças se conectam hoje (modelo de segurança atual) e o que muda com o
[Plano_Modernizacao_Seguranca.md](../Docs/Plano_Modernizacao_Seguranca.md).

## Hoje

```
                         Usuários do domínio (navegador)
                                     │  http://finops.swmintl.com  (Windows auth / Negotiate)
                                     ▼
 ┌──────────────────────────── pir-app-iis01 ─────────────────────────────┐
 │                                                                         │
 │   IIS: site FinOps  (C:\inetpub\FinOps)          Task Scheduler:         │
 │   app pool FinOps (ApplicationPoolIdentity)      AzureFinOps-Collect     │
 │   AzureFinOps.Api + wwwroot (Angular)            (diária)                │
 │        │  web.config:                                 │                  │
 │        │   - connection string (login SQL da API)     │ C:\Services\     │
 │        │   - Tenant/Client ID + Client Secret         │  FinOpsCollector │
 │        │                                              │ .env:            │
 │        │                                              │  - login SQL do  │
 │        │                                              │    coletor       │
 │        │                                              │  - Client Secret │
 └────────┼──────────────────────────────────────────────┼──────────────────┘
          │ lê                                           │ escreve
          ▼                                              ▼
   ┌──────────────── pir-sql-db01.swmintl.com / FinOps (schema cost) ─────────┐
   │ CostFact, IngestionLog, AzureInventory, AzureRetailPrice, AzureCommitment │
   │ VmInventorySnapshot ... VmCostAllocation (Custo por VM)                   │
   └───────────────────────────────────────────────────────────────────────────┘
          │                                              │
          │ forecast                                     │ exports FOCUS, inventário,
          ▼                                              ▼ preços, reservas
   Cost Management API                    Blob Storage (exports) · Resource Graph
                                          · Retail Prices API · Reservations API
          ▲                                              ▲
          └──────────── App registration (Client Secret) ┘
```

| Componente | Onde | Identidade | Segredos |
|---|---|---|---|
| API + frontend | IIS, site `FinOps`, `C:\inetpub\FinOps` | `IIS AppPool\FinOps` | `web.config` (só no servidor) |
| Coletor | `C:\Services\FinOpsCollector`, task `AzureFinOps-Collect` | Conta de serviço da task | `.env` (só no servidor) |
| Banco | `pir-sql-db01.swmintl.com`, banco `FinOps` | Logins SQL da API (leitura) e do coletor | — |
| Azure | App registration do FinOps | Service principal | Client Secret (expira: renovar nos dois arquivos) |

Arquivos que **só existem no servidor** e nenhuma atualização sobrescreve: `C:\inetpub\FinOps\web.config`,
`C:\inetpub\FinOps\appsettings*.json` (se houver), `C:\Services\FinOpsCollector\.env`, `.venv` e `logs`.

## Depois do plano de segurança

```
              FinOps Server (pir-app-iis01)
                         │
                       gMSA  SWMINTL\_svc_finops$
                         │
              ┌──────────┴──────────┐
              ▼                     ▼
       IIS (app pool)        AzureFinOps-Collect
              │                     │
              ├──────────┬──────────┤
              ▼          ▼          ▼
         SQL Server   Azure Key Vault (swm-kv-infra01)
      (Integrated          │
        Security)          ▼
                    App Registration secret
                           │
                           ▼
                   Azure (Cost Mgmt, Storage, Resource Graph)
```

Sem senha SQL e sem Client Secret em arquivo; site em `https://`.
