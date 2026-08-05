# Prompt Completo para GitHub Copilot

Quero criar um **aplicativo web corporativo** para análise e relatórios de custos do Azure.

## 🎯 Objetivo
- Aplicativo altamente atrativo e funcional.
- Design premium e responsivo.
- Relatórios e gráficos interativos de alta qualidade.
- Comparações de custos por período (dia, semana, mês, ano).
- Comparações por categorias de produtos (VM, Storage, Backup, Network, VPN).
- Exportação de relatórios em PDF/Excel.
- Forecasting de custos futuros e alertas de anomalias.

---

## 🛠️ Tecnologias Obrigatórias

### Frontend
- **Angular + TypeScript** para estrutura e lógica.
- **TailwindCSS** para design premium e responsivo.
- **Highcharts ou ECharts** para gráficos interativos.
- **Dark/Light Mode** e animações sutis para UX moderna.

### Backend
- **.NET (C#)** para APIs REST.
- **Entity Framework Core** para integração com SQL Server.
- **Autenticação via Azure AD** (OAuth2/OpenID Connect).
- Endpoints para:
  - Coletar dados da **Azure Cost Management API**.
  - Processar arquivos exportados (CSV/JSON).
  - Expor dados para o frontend e relatórios.

### Banco de Dados
- **SQL Server** como padrão corporativo.
- Tabelas para:
  - Custos por recurso.
  - Categorias (VM, Storage, Backup, Network, VPN).
  - Histórico de custos por período.
  - Usuários e permissões (RBAC).

### Relatórios
- **Power BI Embedded** para dashboards executivos.
- **Grafana Managed** para dashboards operacionais em tempo real.

### Python (opcional)
- Scripts para ETL de arquivos CSV/JSON.
- Forecasting de custos futuros.
- Detecção de anomalias em consumo.
- Hospedagem em **Azure Functions** ou **Azure Container Apps**.

---

## 📊 Funcionalidades Detalhadas
- **Filtros dinâmicos**: selecionar período e categoria de produto.
- **Dashboards comparativos**: evolução de custos lado a lado.
- **Drill-down**: detalhar custos por tipo de recurso, região ou subscription.
- **Alertas de custo**: notificações quando limites são ultrapassados.
- **Exportação**: relatórios em PDF/Excel.
- **Forecasting**: previsão de custos futuros com ML/estatística.
- **Controle de acesso (RBAC)**: administrador, analista, visualizador.

---

## 🏗️ Arquitetura Esperada
1. **Coleta de dados**: via Azure Cost Management API ou exportações CSV/JSON.
2. **Python (opcional)**: ETL e análises avançadas.
3. **Backend .NET (C#)**: regras de negócio e APIs REST.
4. **SQL Server**: armazenamento estruturado.
5. **Frontend Angular + TypeScript**:
   - TailwindCSS para design premium.
   - Highcharts/ECharts para gráficos.
6. **Relatórios corporativos**: Power BI Embedded ou Grafana.
7. **Usuário final**: dashboards interativos e relatórios premium.

---

## 🚀 Tarefas iniciais para Copilot
1. Criar a estrutura do projeto Angular com TailwindCSS.
2. Configurar backend .NET com API REST conectada ao SQL Server.
3. Implementar autenticação via Azure AD.
4. Criar componentes de gráficos com Highcharts/ECharts.
5. Preparar endpoints para integração com Power BI Embedded.
6. Criar modelo de dados para custos e categorias no SQL Server.
7. Implementar exportação de relatórios em PDF/Excel.
8. (Opcional) Adicionar scripts Python para forecasting e ETL.

---

## ✅ Resultado Esperado
Um aplicativo:
- **Funcional**: coleta, processa e exibe custos do Azure.
- **Atrativo**: design premium e gráficos interativos.
- **Inteligente**: análises comparativas e preditivas.
- **Corporativo**: seguro, escalável e alinhado ao padrão da empresa.
