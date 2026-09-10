# 🌐 Aplicativo AzureFinOPs
	Descrição:  Aplicativo Web para controle de Custos Azure
	Desenvolvedor: Bruno Franco

## Status de execução (2026-08)

Entregue até o momento:

- Módulo 0 (Fundação de dados) finalizado.
- Módulo 1 (Coleta/ingestão) finalizado.
- Módulo 2 (Backend API) finalizado.
- Módulo 3 (Dashboard Main Cost) finalizado.
- Módulo 4 (Dashboard por categoria) finalizado.
- Módulo 7 (Dashboard reservations) finalizado.


Observação:

- Os itens abaixo permanecem como visão de roadmap e backlog evolutivo.

## 🔑 Tecnologias Recomendadas

### 1. Front-end (UI/UX Premium)
- **Frameworks**: Angular
- **Bibliotecas de gráficos**:
  - D3.js ou Chart.js (gráficos customizados)
  - Highcharts ou ECharts (visualizações premium e interativas)
- **Design System**:
  - Angular Material (Material Design)
  - TailwindCSS (estética moderna e consistente)

### 2. Backend
- Entity Framework Core no .NET
- APIs REST criadas em .NET

### 3. Banco de dados 
- SQL Server

### 4. Hosting
- IIS

## ✅ Recomendação Final
A arquitetura ideal para um app funcional e atrativo seria:

- Usar Angular + TypeScript para a lógica e estrutura.
- Usar TailwindCSS para ter liberdade criativa no design premium.
- Integrar bibliotecas de gráficos avançados (Highcharts, ECharts) para relatórios e dashboards
- Nenhuma dependencia externa, tudo rodando localmenente no backend e frontend. Nenhuma chamada externa para internet para , por exemplo, acessar CDNs, fontes ou outro componente.

## Layout/Design moderno
	- Padrão de cores, logotipos, ícones e outros componentes
	- Padrão de reports
	- Menus superiores e modernos
	- Gráficos avançados
	- Design responsivo para layouts modernos
	- Alternância **Dark/Light Mode**
	- Animações sutis em gráficos e cards para fluidez
	- Dashboards interativos e relatórios premium

## Dashboard Principal
	- Presença de filtros dinâmicos que alteram a exibição do dashboard de acordo com as subscriptions, type of recurso, data (dia/mês/ano/custom)
	- Drill-down
	- Gráfico tipo linhas para o custo mês a mês por subscription, traçando uma linha para a média e o próximo mês sempre exibindo o "Forecast" previsto. 
		- Presença da tabela com os custos logo abaixo do gráfico.
	- Lista dos Type of recursos (em forma de barra lateral) contendo o custo 
	- Lista dos 15 recursos mais caros (em forma de barra lateral)
	- Lista das 10 VMs mais caras
	- Mostrar alertas , desvios de custo
	- Sumário das Reservas

## Dashboard Recursos - por categoria
   - VMS e seus custos
   - SQL Servers e seus custos
   - Custos com backups (vault)
   - Custos com storage accounts
   - Custos com APP Servers / Applicatiosn
   - Cusco com rede (firewall/bastion ...) 
 
## Dashboard Advisor 
	- Recomendações de custos de forma mais clara, explicando exatamente qual recurso deve ser verificado

## Dashboards comparativos 
	- graficos e tabelas "lado a lado"
	- Possibilidade de comparar os dados por dia/mês/ano

## Dashboard de consulta avançada, 
	- Usar qualquer informação como filtro
	- Exportar para Excel , csv e gerar pdfs

## Dashboard "Reservas Azure" contratadas
	- Lista
	- vencimento
	- informações do que foi contratado
	- uso
	- alocação das VMs
	- relatório de VMs com Reserva e sem reserva

## Reports
	- PDFs gerenciais com gráficos, informações de custos, top recursos por custo , tendencias, reservas/uso, alertas e outras informações importantes
	- provavelmente uma consolidação das informações mais importantes dos dashboards

## E-mail
	- E-mail diário se tiver alertas e desvios de custo
	- E-mail diário se for detectado a criação ou a exclusão de um novo recurso na Azure
	- E-mail semanal de custos
	- E-mail mensal com o PDF gerencial sendo enviado sempre no primeiro dia do mês
	- Tudo podendo se controlado pelo um dashboard de administração

## Forma de coleta de dados.
	- Tudo deve ser coletado e importado automaticamente
	- Espaço entre as coletas definido em um dashboard de administração (quantidade / hora)
	- Custos: diariamente consultar os arquivos de export que são gerados pela Azure e armazenados em um Blob Storage (failback , possibilidade de forçar uma importação manual)
	- Custos: segunda opção - usar Azure Cost Management API para coletar diretamente os dados
	- Usar APIs e Azure Graph com conexão direta para coletar dados adicionais e reservas 

## Idiomas
	- Português Brasil
	- Inglês
	- Frances
	- Espanhol *
	- Bandeirinha ao lado do perfil do usuário para troca rápida 

## Perfil do usuário
	- Permitir selecionar idioma preferencial
	- Inserir foto
	- Completar informações de dados não importados do AD
	- Modo claro / escuro / de acordo com o sistema
	- Bloquear recebimento de email (Talvez)
	- Definir qual email quer receber (Talvez)
	
## Administração
	- Modulo separado da aplicação principal que pode ser acessado pela url meusite/Admin
	- Usuário inicial local para administração. Administrator com senha definida por variável e/ou appsetings 
	- Conter controle de usuário por importação do Active Directory
		- Usuários no AD que são importados automaticamente para o sistema através de grupos de segurança criados no AD
		- Cada Grupo estará ligado a uma role do sistemas
		- Está tela deve permitir visualizar informações importantes do usuário como Nome / conta do ad / Email / Pais/Site 
		- Permitir configurar informações adicionais para o usuário, como por exemplo idioma default
		- Area para configurar o período de sincronização dos usuários (até 4x ao dia) e um botão para forçar sincronização instantânea
	- Tela para criação e gerencia de roles (responsabilidades)
	- Tela de administração e setup do servidor de e-mail
	- Tela de administração das triggers de envio de e-mail (inclusive selecionar qual usuário ou grupo receberá as informações
	- Tela de administração das rotinas de import manual / APIs dos dados (botão para forçar uma sincronização)

## APP Simplificado para Mobile
	- Dashboard Principais Simplificados
	- Tela de Alertas
	- Filtros básicos
	- Notificações no celular 
		- habilitar / desabilitar no perfil do usuário
		- Notificação de novos dados disponíveis 
		- Notificação de alertas
	- Talvez um login não associado ao Active Directory
	- Android
	- IPhone (burocracia Apple)

## Implementação por etapas
	- Criação dos layouts / designs
	- Backend
		- Banco de dados
		- APIs
		- Integração e coleta de dados
	- Frontend
		- Idioma principal - Inglês
		- Modulo Dashboard
		- Dashboard de comparação
   		- Tela de consulta avançada
		- Tela de controle das "Reservas"
		- Perfil do usuário
		- Reports
		- Idiomas alternativos
	- Administração
		- Modulo usuário/ responsabilidades
		- Setup e-mail e triggers
		- Integração/importação
	- APP Simplificado para Mobile

## Resultado Esperado

	Um aplicativo:
		- Funcional: coleta, processa e exibe custos do Azure
		- Atrativo: design premium e gráficos interativos
		- Inteligitente
