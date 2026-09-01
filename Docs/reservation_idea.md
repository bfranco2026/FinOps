Bruno, agora ficou claro porque você não encontrou uma query por trás do dashboard Reservations.

O portal de Azure Reservations não consulta diretamente o Azure Resource Graph nem uma tabela visível no Cost Management. Ele usa dados internos do serviço de Reservations. Porém, ao abrir a reserva e clicar em Download as CSV, o Azure exporta exatamente o relacionamento que você quer: Reservation → Recursos que consumiram o benefício.

Pelo CSV que você anexou, a reserva:

Reserva: RI_VM_Shared_1y_Standard_f4s_v2
SKU reservada: Standard_F4s_v2
Região: eastus
Quantidade reservada: 1

está sendo aplicada principalmente à VM:

AZR-MerakiVMX01-US-E
Resource Group MRG-CISCO-MERAKI-VMX-20240222144911

e eventualmente também:

AZR-CISCO-CONNECTOR-PRIMARY-2
AZR-CISCO-CONNECT05

graças ao Instance Size Flexibility.

O problema do Dashboard nativo

A tela principal de Reservations mostra:

Reserva	SKU	UtilizaçãoRI_VM_Shared_1y_Standard_f4s_v2	Standard_F4s_v2	100%

Mas ela não mostra quais VMs estão consumindo a reserva.

Para descobrir isso você precisa abrir cada reserva individualmente e consultar a seção:

Daily usage breakdown

ou exportar o CSV.

Isso não escala quando você tem 29 reservas.

O dashboard que eu construiria no Azure FinOps

Você já possui duas fontes de dados:

Fonte 1 - Inventário

Resource Graph

Tabela exemplo:

AzureResources

ResourceIdVmName
VmSize
ResourceGroup
Subscription
Region
Fonte 2 - Reservations

Export dos CSV de utilização.

Tabela:

ReservationUtilization


| ReservationId | | ReservationName | | ReservationSku | | Date | | ResourceId | | ResourceName | | ResourceGroup | | QuantityUsed |

Depois da carga você consegue montar uma visão única:

vw_ReservationCoverage


| Reservation | | SKU Reservada | | VM | | Tamanho da VM | | RG | | Subscription | | Utilização | | Coberta por RI |

Exemplo:

Reservation	Reserved SKU	VM	VM SizeRI_F4s_v2	F4s_v2	AZR-MerakiVMX01-US-E	F4s_v2
RI_F4s_v2	F4s_v2	AZR-CISCO-CONNECTOR-PRIMARY-2	F4s_v2
RI_F4s_v2	F4s_v2	AZR-CISCO-CONNECT05	F2s_v2
O que eu exibiria no dashboard Angular
Widget 1
Reservations Coverage
Reserva	SKU	Qty	UtilizaçãoRI_F4s_v2	F4s_v2	1	100%
Widget 2
Recursos Consumindo a Reserva

| VM | | Resource Group | | Vm Size | | Horas Cobertas | | % |

Exemplo:

| AZR-MerakiVMX01-US-E | MRG-CISCO-MERAKI-VMX-20240222144911 | F4s_v2 | 24h | 100% |

Widget 3
Reservations sem consumo

Muito útil para FinOps.

Utilization < 80%


Mostrar:

Reserva
SKU
Custo anual
Utilização %

Assim você identifica oportunidades de cancelamento ou troca.

Widget 4
VMs elegíveis sem RI

Correlacionando:

AzureResources


com

ReservationUtilization


Você consegue descobrir:

VM Standard_D8as_v5
Rodando 24x7
Sem cobertura de Reservation
Sem Savings Plan

e calcular potencial de economia.

Essa é provavelmente a tela mais valiosa do seu projeto FinOps.

Como obter os dados sem exportar CSV manualmente

O ponto mais importante:

não existe hoje no FOCUS export a informação de qual Reservation foi aplicada em cada VM.

O FOCUS mostra:

Cost
AmortizedCost
Pricing
Savings Plan

Mas não entrega o mapeamento completo:

Reservation X
↓
aplicada na VM Y


Por isso o dashboard de Reservations precisará de uma coleta separada do Cost Export.

Eu vejo três opções:

Opção A (recomendada)

API Reservations Details

Microsoft.Capacity


Consultar diariamente:

GET
/providers/Microsoft.Capacity/reservationOrders


e

GET
/providers/Microsoft.Capacity/reservationOrders/{id}/reservations/{id}

Opção B

Automatizar download dos CSVs exportados.

Não gosto muito.

Opção C (melhor arquitetura)

Usar a API de consumo que retorna:

Reservation utilization
Reservation details
Reservation summaries

e gravar no SQL Server junto com o inventário.

Aí seu Azure FinOps terá:

✅ Custos (FOCUS)
 ✅ Inventário (Resource Graph)
 ✅ Azure Hybrid Benefit
 ✅ Reservations
 ✅ Savings Plans

tudo correlacionado em um único dashboard Angular.

Na verdade, para o seu projeto, eu trataria Reservations como um módulo próprio, exatamente da mesma forma que você está planejando fazer para AHB, porque os dados vêm de uma origem diferente do FOCUS e precisam ser correlacionados com o inventário para gerar valor real.