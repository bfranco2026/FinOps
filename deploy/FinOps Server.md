# FinOps Server

```
                         Usuários do domínio (navegador)
                                     │  https://finops.swmintl.com (443, SNI; o http 8080 só redireciona)
                                     │  Windows auth (Kerberos, SPN HTTP/finops.swmintl.com na gMSA)
                                     ▼
 ┌──────────────────────────── pir-app-iis01 (Azure Arc) ─────────────────────────┐
 │                                                                                │
 │                          gMSA  SWMINTL\_svc_finops$                            │
 │                     ┌──────────────┴──────────────┐                            │
 │                     ▼                             ▼                            │
 │   IIS site FinOps (C:\inetpub\FinOps)    Task AzureFinOps-Collect (diária)      │
 │   API .NET 8 + wwwroot (Angular)         C:\Services\FinOpsCollector (Python)   │
 │   web.config: só valores não secretos    .env: só valores não secretos          │
 │                     │                             │                            │
 │                     └─────── grupo local ─────────┘                            │
 │              "Hybrid agent extension applications" (token da managed identity) │
 └─────────┬───────────────────────┬───────────────────────────────┬──────────────┘
           │ Integrated Security    │ managed identity do Arc       │
           ▼                        ▼                               │
  SQL pir-sql-db01 / FinOps   Key Vault swm-kv-infra01              │
  (schema cost)               (private endpoint, RBAC)              │
                              FinOps--Azure--TenantId               │
                              FinOps--Azure--ClientId               │
                              FinOps--Azure--ClientSecret           │
                                        │                           │
                                        ▼                           ▼
                              App registration do FinOps ──► Cost Management (forecast)
                                                         ──► Blob Storage (exports FOCUS)
                                                         ──► Resource Graph, Reservations
```

| Componente | Onde | Identidade | Configuração |
|---|---|---|---|
| API + frontend | IIS, site `FinOps`, `C:\inetpub\FinOps` | gMSA `SWMINTL\_svc_finops$` | `web.config` do servidor, sem segredos |
| Coletor | `C:\Services\FinOpsCollector`, task `AzureFinOps-Collect` | A mesma gMSA | `.env` do servidor, sem segredos |
| Banco | `pir-sql-db01.swmintl.com`, banco `FinOps` | Login Windows da gMSA | — |
| Azure | App registration do FinOps | Service principal | Tenant, Client ID e Secret **só** no Key Vault |
| Key Vault | `swm-kv-infra01` (o mesmo do BackupOps) | Managed identity do Arc do servidor (*Key Vault Secrets User*) | Segredos `FinOps--*` |

Ficam **só no servidor** e nenhuma atualização sobrescreve:
- `C:\inetpub\FinOps\web.config`;
- `C:\Services\FinOpsCollector\.env`, `.venv` e `logs`.

Nenhum desses arquivos tem segredo. Em produção, a API e o coletor se recusam a rodar se encontrarem um.

Expirações a acompanhar:
- o client secret: alerta `SecretNearExpiry` no vault;
- o certificado autoassinado do site: 2 anos a partir da criação.
