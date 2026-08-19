Bruno, na verdade essa é a parte mais fácil do projeto.

O segredo é usar o ResourceId como chave de integração.

FOCUS

Nos arquivos FOCUS você normalmente encontra algo parecido com:

ResourceId
/subscriptions/xxx/resourceGroups/rg-prod/providers/Microsoft.Compute/virtualMachines/vm-sql01

ResourceName
vm-sql01

ResourceType
Microsoft.Compute/virtualMachines

BilledCost
120.50

EffectiveCost
95.20

ChargePeriodStart
2026-08-01


O ResourceId é único dentro do Azure.

Resource Graph

Você coleta:

resources
| project
    id,
    name,
    type,
    subscriptionId,
    sku=tostring(sku.name),
    location,
    licenseType=tostring(properties.licenseType)


Retorno:

id
/subscriptions/xxx/resourceGroups/rg-prod/providers/Microsoft.Compute/virtualMachines/vm-sql01

name
vm-sql01

licenseType
Windows_Server

sku
Standard_D8s_v5


Observe que:

FOCUS.ResourceId
=
ResourceGraph.id

Modelagem que eu faria
Tabela custos
CREATE TABLE dbo.FocusCost
(
    ResourceId NVARCHAR(1000),
    BillingPeriod DATE,
    EffectiveCost DECIMAL(18,4),
    BilledCost DECIMAL(18,4),
    SubscriptionId UNIQUEIDENTIFIER
)

Inventário
CREATE TABLE dbo.AzureInventory
(
    ResourceId NVARCHAR(1000),
    ResourceName NVARCHAR(255),
    ResourceType NVARCHAR(255),
    Sku NVARCHAR(255),

    vCpu INT,
    MemoryGB INT,

    LicenseType NVARCHAR(100),

    HybridBenefitEnabled BIT,

    LastInventoryDate DATETIME
)

JOIN

Depois fica simples:

SELECT
    c.ResourceId,
    i.ResourceName,
    i.Sku,
    i.vCpu,
    i.MemoryGB,

    i.HybridBenefitEnabled,

    SUM(c.EffectiveCost) AS CurrentCost

FROM dbo.FocusCost c
INNER JOIN dbo.AzureInventory i
    ON c.ResourceId = i.ResourceId

GROUP BY
    c.ResourceId,
    i.ResourceName,
    i.Sku,
    i.vCpu,
    i.MemoryGB,
    i.HybridBenefitEnabled

O problema real: calcular "quanto pagaria sem benefício"

Aqui o FOCUS sozinho não resolve.

Você tem 3 caminhos.

Opção A (recomendada)

Consumir Azure Retail Prices API.

Para cada SKU:

Standard_D8s_v5


você consulta:

Preço PAYG Windows
Preço PAYG SQL


e grava numa tabela local.

Exemplo:

dbo.AzureRetailPrice

SKU	Region	PAYGStandard_D8s_v5	Brazil South	0.78
Standard_D8s_v5 Windows	Brazil South	1.02

Depois:

Economia =
Preço Sem Benefício
-
Preço Atual

Opção B (minha favorita para AzureFinOps)

Criar snapshots de preços.

Tabela:

dbo.AzureResourceCostModel

SKU	Benefit	HourlyCostD8s_v5	PAYG	1.00
D8s_v5	AHUB	0.70

Assim o cálculo é instantâneo e não depende de API durante a exibição.

Opção C

Usar Cost Management Query API.

Mas eu não gosto para este caso.

Ela mostra o que foi cobrado.

Ela não responde bem:

Quanto eu pagaria se não tivesse AHB?

Como detectar AHB
Windows VM
LicenseType = Windows_Server


indica Azure Hybrid Benefit.

SQL VM

No recurso:

Microsoft.SqlVirtualMachine/sqlVirtualMachines


você verá:

LicenseType = AHUB


ou

LicenseType = PAYG

Azure SQL Database
licenseType = BasePrice


normalmente significa Hybrid Benefit.

SQL Managed Instance
licenseType = BasePrice


também costuma indicar AHB.

Minha recomendação para o seu AzureFinOps

Eu faria 3 pipelines:

Pipeline 1

FOCUS

Blob
  -> SQL


(diário)

Pipeline 2

Inventário

Resource Graph
  -> SQL


(diário)

Pipeline 3

Tabela de preços

Retail Price API
    -> SQL


(semanal)

Depois uma view:

vw_HybridBenefitAnalysis


retornando:

Subscription
ResourceGroup
ResourceName
ResourceType

SKU
vCPU
RAM

AHB Enabled

ActualCost
EstimatedCostWithoutAHB

Savings
SavingsPercent


Para as 5 subscriptions da SWM, essa arquitetura escala muito bem e continua alinhada com o desenho que você definiu para o AzureFinOps: SQL Server + IIS + .NET, sem Power BI nem Grafana. O elo principal entre FOCUS e inventário será o ResourceId, que tende a ser muito mais confiável do que correlacionar por nome de recurso.