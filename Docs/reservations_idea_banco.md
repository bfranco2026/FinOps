Sim. Pela arquitetura que você vem montando no Azure FinOps, eu faria a view baseada em 3 tabelas principais:

Reservations
ReservationApplications
AzureResources


Onde:

Reservations
ReservationId
ReservationName
ReservationSku
Region
Quantity
ExpirationDate
Renewal

ReservationApplications

(vem da API/CSV de utilização)

ReservationId
UsageDate
SubscriptionId
ResourceGroup
ResourceName
ResourceSku
ReservationAppliedQuantity
NormalizedQuantity

AzureResources

(vem do Resource Graph)

ResourceId
ResourceName
ResourceGroup
SubscriptionId
ResourceType
VmSize
Location
PowerState
Tags

View vw_ReservationCoverage
CREATE VIEW dbo.vw_ReservationCoverage
AS
SELECT
    r.ReservationId,
    r.ReservationName,
    r.ReservationSku,
    r.Region,

    a.UsageDate,

    a.SubscriptionId,
    a.ResourceGroup,
    a.ResourceName,

    ar.ResourceId,
    ar.ResourceType,
    ar.VmSize,
    ar.Location,

    a.ResourceSku,

    a.ReservationAppliedQuantity,
    a.NormalizedQuantity,

    CASE
        WHEN r.ReservationSku = a.ResourceSku
            THEN 'Exact Match'
        ELSE 'Flexibility'
    END AS CoverageType

FROM dbo.ReservationApplications a
INNER JOIN dbo.Reservations r
    ON a.ReservationId = r.ReservationId

LEFT JOIN dbo.AzureResources ar
    ON ar.ResourceName = a.ResourceName
    AND ar.ResourceGroup = a.ResourceGroup;
GO

Resultado esperado
Reservation	ReservationSku	VM	VmSize	CoverageRI_F4s_v2	Standard_F4s_v2	AZR-MerakiVMX01-US-E	Standard_F4s_v2	Exact Match
RI_F4s_v2	Standard_F4s_v2	AZR-CISCO-CONNECT05	Standard_F2s_v2	Flexibility

No CSV que você exportou aparecem exatamente situações assim: a reserva Standard_F4s_v2 foi usada principalmente pela VM AZR-MerakiVMX01-US-E, mas em alguns dias parte da capacidade foi consumida também pela VM AZR-CISCO-CONNECT05 (Standard_F2s_v2) através do mecanismo de Instance Size Flexibility.

Eu adicionaria também um percentual de utilização

Para facilitar o dashboard:

CREATE VIEW dbo.vw_ReservationCoverageSummary
AS
SELECT
    r.ReservationId,
    r.ReservationName,
    r.ReservationSku,
    r.Region,

    COUNT(DISTINCT a.ResourceName) AS ResourcesCovered,

    SUM(a.NormalizedQuantity) AS TotalNormalizedQuantity,

    MIN(a.UsageDate) AS FirstSeen,
    MAX(a.UsageDate) AS LastSeen

FROM dbo.Reservations r
INNER JOIN dbo.ReservationApplications a
    ON r.ReservationId = a.ReservationId

GROUP BY
    r.ReservationId,
    r.ReservationName,
    r.ReservationSku,
    r.Region;
GO

O que eu faria no seu projeto

Como você já decidiu correlacionar:

FOCUS
Resource Graph
Azure Hybrid Benefit
Reservations

eu criaria uma tabela de dimensão única chamada:

DimAzureResource


com:

ResourceId
ResourceName
SubscriptionId
ResourceGroup
ResourceType
VmSize
Region


e todas as tabelas de fato apontariam para ela:

FactCostFocus
FactReservationUsage
FactAHB
FactSavingsPlan


Aí a vw_ReservationCoverage ficaria ainda mais simples e performática, além de permitir telas como:

VM Detail
VM	Cost	RI	Savings Plan	AHBAZR-MerakiVMX01-US-E	$120	Sim	Não	Não

que é exatamente o tipo de dashboard FinOps que normalmente não existe nativamente no Azure.