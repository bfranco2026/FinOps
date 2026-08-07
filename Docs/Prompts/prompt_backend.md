Quero criar um backend em **.NET (C#)** para um aplicativo web de relatórios de custos do Azure.

- Usar **ASP.NET Core Web API**.
- Conectar ao **SQL Server** via **Entity Framework Core**.
- Criar modelos de dados:
  - Custos (id, categoria, valor, data, subscription, região).
  - Usuários e permissões (RBAC).
- Endpoints REST:
  - GET custos por período (dia, semana, mês, ano).
  - GET custos por categoria (VM, Storage, Backup, Network, VPN).
  - POST para importar arquivos CSV/JSON de custos.
  - GET para relatórios agregados (totais, médias, comparações).
- Implementar **autenticação via Azure AD** (OAuth2/OpenID Connect).
- Preparar endpoints para integração com **Power BI Embedded**.
- Adicionar suporte a exportação de relatórios em PDF/Excel.
