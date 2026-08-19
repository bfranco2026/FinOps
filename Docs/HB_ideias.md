Bruno, pelo que você descreveu do seu projeto AzureFinOps, o FOCUS sozinho não é suficiente para montar a visão completa de Azure Hybrid Benefit (AHB) que você quer.

Inclusive, encontrei um documento interno da SWM que já faz exatamente esse tipo de análise e identifica VMs e SQL com AHB ativo, vCPU e RAM. Nele aparecem exemplos como as VMs SQL azr-qis-db01, azr-qissoft01, azr-qis-db00, etc., marcadas com AHUB, juntamente com vCPUs e memória.

O que você quer entregar

Tabela semelhante a:

Resource	Tipo	SKU	vCPU	RAM	AHB Ativo	Custo Atual	Custo Sem AHB	Economia
vm-prod01	VM	D8s_v5	8	32 GB	Sim	$100	$130	$30
sql-prod01	Azure SQL DB	GP_Gen5_8	8	-	Sim	$200	$280	$80

E ainda:

Total economizado por Resource
Total economizado por tipo de workload
Windows VM
SQL VM
Azure SQL Database
SQL Managed Instance

Analisar custos da VM e recomendar a ativação do AHB se necessário

O que vem do FOCUS

O FOCUS já entrega:

✅ ResourceId
✅ ResourceName
✅ Subscription
✅ ResourceType
✅ Location
✅ SKU (em muitos serviços)
✅ BilledCost
✅ EffectiveCost
✅ ListCost
✅ Pricing data
✅ Amortized Cost
✅ ChargeCategory
✅ ServiceName
✅ PublisherType

Portanto, do ponto de vista financeiro, o FOCUS já resolve grande parte do problema.

O que o FOCUS NÃO entrega

Normalmente ele não entrega de forma confiável:

❌ Quantidade de memória
❌ Quantidade de vCPU
❌ Flag Azure Hybrid Benefit habilitado
❌ LicenseType
❌ SQL License Model
❌ Edition SQL
❌ Azure Hybrid Benefit Windows
❌ Azure Hybrid Benefit SQL

Para isso você precisará consultar o Azure Resource Manager.

Minha recomendação
Fonte 1 (já existente)

FOCUS Export

Você já possui:

Blob Storage
    -> FOCUS CSV/Parquet
Importar para: SQL Server


Fonte 2 (nova)
Azure Resource Graph ou ARM API
-Essa será a fonte de inventário.

Ela retorna:

VM
{
  "vmSize": "Standard_D8s_v5",
  "licenseType": "Windows_Server",
  "numberOfCores": 8,
  "memoryGB": 32
}

SQL VM
{
  "sqlImageOffer": "SQL2022-WS2022",
  "sqlSku": "Standard",
  "licenseType": "AHUB"
}

Azure SQL Database
{
  "azureHybridBenefit": true,
  "vCores": 8,
  "serviceTier": "General Purpose"
}

SQL Managed Instance
{
  "licenseType": "BasePrice"
}


O campo:

BasePrice


normalmente indica uso de Azure Hybrid Benefit.

Melhor tecnologia para coletar

Para o seu cenário eu faria:

Python


ou

.NET Worker Service


consultando:

Azure Resource Graph


e não Azure REST individual.

Motivo:

Resource Graph faz uma única consulta para todas as subscriptions.

Exemplo:

resources
| where type == 'microsoft.compute/virtualmachines'
| project
    name,
    subscriptionId,
    vmSize=tostring(properties.hardwareProfile.vmSize),
    licenseType=tostring(properties.licenseType)


Para SQL VMs:

resources
| where type == 'microsoft.sqlvirtualmachine/sqlvirtualmachines'


Para Azure SQL:

resources
| where type == 'microsoft.sql/servers/databases'

Como calcular economia

Aqui está o ponto mais importante.

-Não tente calcular usando tabela estática de preços.
-Use os próprios dados do Cost Management.

Método 1 (recomendado)

Cost Management Query API

Ela consegue retornar:

-Actual Cost
-Amortized Cost
-List Cost


Com isso:

Economia = ListCost - EffectiveCost


ou

Economia = Sem benefício - Com benefício


dependendo da coluna disponível.

Método 2

-Retail Prices API

Microsoft disponibiliza:
  https://prices.azure.com/api/retail/prices


Mas eu NÃO recomendo.

Você precisará mapear:

região
SKU
OS
SQL edition
tipo de licença

e a manutenção fica enorme.

Arquitetura que eu implementaria no AzureFinOps
Módulo Importação FOCUS
        |
        v
   dbo.FocusCost

Módulo Inventário Azure
(Resource Graph)
        |
        v
dbo.AzureInventory

Módulo Correlação
        |
        v
vw_HybridBenefit



Onde:

dbo.AzureInventory


teria:

ResourceId
SubscriptionId
ResourceType
ResourceName
Sku
vCpu
MemoryGB
LicenseType
HybridBenefitEnabled
SqlEdition


E a view:

vw_HybridBenefit


retornaria:

Subscription
ResourceName
ResourceType
Sku
vCpu
MemoryGB
HybridBenefitEnabled
CurrentCost
EstimatedCostWithoutAHB
Savings

Resposta curta à sua pergunta

Sim, você precisará de mais do que os exports FOCUS.

Eu usaria:

FOCUS Export (já possui) para custos.
Azure Resource Graph para inventário e identificação do Azure Hybrid Benefit.
Opcionalmente Cost Management Query API para validar cálculos de economia.

Para o AzureFinOps que você está construindo em SQL Server + IIS + .NET, essa combinação é a mais simples, escalável e evita depender de Power BI ou Grafana, exatamente como você definiu para o projeto. Além disso, com apenas uma identidade de aplicação (Service Principal com Reader nas subscriptions), você consegue coletar todas as 5 subscriptions de forma centralizada.