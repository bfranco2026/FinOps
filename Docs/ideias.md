# 🌐 Aplicativo Web de Custos Azure

## 📊 Funcionalidades Analíticas
- Comparações de custos por **dia, semana, mês e ano**.
- Comparação de custos por **categorias de produtos**:
  - VM
  - Storage
  - Backup
  - Network
  - VPN
- Filtros dinâmicos para períodos e categorias.
- Dashboards comparativos lado a lado.
- Drill-down: detalhamento por tipo de recurso, região ou subscription.
- Forecasting: previsão de custos futuros com modelos estatísticos/ML.
- Alertas de custo: notificações quando limites são ultrapassados.

---

## 🎨 Experiência Visual Premium
- Gráficos avançados com **Highcharts**, **ECharts** ou **Power BI Embedded**.
- Design responsivo com **TailwindCSS** para layouts modernos.
- Alternância **Dark/Light Mode**.
- Animações sutis em gráficos e cards para fluidez.

---

## 🔐 Funcionalidades Corporativas
- **Autenticação via Azure AD**.
- **Controle de acesso (RBAC)**: administrador, analista, visualizador.
- Exportação de relatórios em **PDF/Excel**.
- Integração com APIs internas para cruzar custos com dados financeiros.

---

## 🐍 Papel do Python
- **ETL de dados**: processar arquivos CSV/JSON exportados do Azure.
- **Análises avançadas**: previsão de custos, detecção de anomalias.
- **Automação**: tarefas agendadas para coleta e enriquecimento de dados.

---

## 🏗️ Arquitetura Recomendada
1. **Coleta de dados**: Azure Cost Management API ou exportações CSV/JSON.
2. **Python (opcional)**: ETL e análises avançadas.
3. **Backend .NET (C#)**: regras de negócio e APIs REST.
4. **SQL Server**: armazenamento estruturado.
5. **Frontend Angular + TypeScript**:
   - **TailwindCSS/Angular Material** para design.
   - **Highcharts/ECharts** para gráficos.
6. **Relatórios corporativos**: Power BI Embedded ou Grafana.
7. **Usuário final**: dashboards interativos e relatórios premium.

---

## ✅ Resultado Esperado
Um aplicativo:
- **Funcional**: coleta, processa e exibe custos do Azure.
- **Atrativo**: design premium e gráficos interativos.
- **Intelig