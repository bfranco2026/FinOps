# Frontend

Angular 22 (componentes standalone) com Tailwind 4 e ECharts 6, em `Frontend`. O build vai para o `wwwroot` da API e é
servido pelo mesmo site IIS: as páginas em `/` e a API em `/api/v1`, sem CORS. Nenhuma biblioteca, fonte ou gráfico é
carregado de CDN.

## Estrutura

| Pasta | Conteúdo |
|---|---|
| `src/app/features/dashboard` | Um componente por dashboard: `main`, `category`, `advisor`, `reservations`, `vm-cost` (rotas em [Arquitetura.md](Arquitetura.md#dashboards)) e o `top-resources-list` compartilhado |
| `src/app/core/services` | Um serviço de API por área (`cost-`, `advisor-`, `commitment-`, `vm-cost-api.service.ts`) e o `filters.service.ts` |
| `src/app/core/models` | Contratos da API em TypeScript |
| `src/styles.css` | Tokens de cor e tipografia da marca ([Docs/Brand](Brand/)) |

Quando um contrato da API muda, atualize juntos: o modelo em `core/models`, o serviço em `core/services` e o
componente.

## Padrões dos dashboards

- **Filtros na URL** (ano, mês, subscription, categoria): a tela sobrevive a um refresh, o link pode ser compartilhado e
  o botão voltar funciona. O `FiltersService` monta os parâmetros da API.
- **Carga em partes:** dados do ano inteiro só são buscados quando ano ou subscription mudam; filtros como categoria
  são aplicados no cliente, e só o ranking do mês é buscado de novo.
- **Cache em memória** por combinação de filtros, e descarte de respostas atrasadas (uma resposta antiga nunca
  sobrescreve a mais nova).
- **Gráficos:** a instância do ECharts é reaproveitada, redesenhada com `requestAnimationFrame` e redimensionada com a
  janela.
- **Visual:** todos os dashboards usam o mesmo shell, largura, barra de filtros e cartões de KPI.

## Rodar no PC

```powershell
cd Frontend
npm install
npm start          # http://localhost:4200; /api, /swagger e /healthz vão para a API em localhost:5134 (proxy.conf.json)
npm run build      # dist/azurefinops-frontend/browser
npm test
```

Requer Node.js 22 LTS. A API precisa estar rodando ([API.md](API.md#rodar-no-pc)).

Publicação em produção: o `build-release.ps1` compila o Angular e o copia para o `wwwroot` do pacote
([deploy/UPDATE.md](../deploy/UPDATE.md) §2). Depois de publicar, os usuários podem precisar de **Ctrl+F5**.
