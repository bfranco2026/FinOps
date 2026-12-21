# Metodologia: Custo por VM

Como o dashboard **VM Cost** (`/vm-cost-dashboard`) calcula o custo mensal de cada VM. As regras são as mesmas do relatório Excel do VMInventory (`build_vm_cost_report.py`). As diferenças estão listadas no fim desta página.

## Princípio

- Só aparecem **meses consolidados**. O mês corrente e os valores parciais não aparecem.
- Todo valor vem de cobrança real dos exports FOCUS (Cost Management). Nada é estimado para "fechar" o mês.
- Todo o custo do mês fica alocado a uma VM ou listado como **não alocado**, com um motivo. `Alocado + Não alocado = Total faturado`, com tolerância de US$ 0,01. Um mês fora dessa tolerância não é publicado.
- Valores em USD.

## Fontes

| Fonte | Uso |
|---|---|
| Exports FOCUS 1.2 (`*-focus-cost`, MonthToDate) carregados na `cost.CostFact` | Todas as cobranças do mês |
| Snapshot diário do Resource Graph (`cost.VmInventorySnapshot`, `VmResourceRelation`, `VmBackupItem`) | Lista de VMs, discos, IPs públicos e mapa VM × vault |

O inventário de um mês é a **união** dos snapshots diários daquele mês: um disco ligado à VM em qualquer dia do mês conta para ela. A cobertura aparece na tela:

| Cobertura | Significado |
|---|---|
| Completo | Há snapshot em todos os dias do mês |
| Parcial | Faltam snapshots em alguns dias; vale a união dos dias disponíveis |
| Snapshot posterior ao mês | Não há snapshot no mês (meses anteriores ao início da coleta, ago–nov/2026). Usa-se o primeiro snapshot posterior, que é a mesma condição do Excel do VMInventory |

## Quando um mês é consolidado

As três condições precisam ser verdadeiras:

1. A data atual é igual ou posterior ao dia 6 do mês seguinte (`VM_COST_CLOSE_DAY`).
2. Para cada um dos 5 exports, o run mais recente está completo, cobre até o último dia do mês e foi gerado depois do fim do mês.
3. A `CostFact` do mês contém exatamente esses runs.

Se a Microsoft reemitir o export de um mês já publicado, o mês é recalculado na execução seguinte do coletor.

## Regras de alocação

| Categoria | Regra | Natureza |
|---|---|---|
| Compute (PAYG) | Cobranças com `ResourceId` = ID da VM, exceto as duas categorias abaixo | Custo direto |
| OS License | Idem, com `x_SkuMeterCategory` contendo "License" | Custo direto |
| Network (VM) | Idem, com `x_SkuMeterCategory` = Bandwidth ou Virtual Network | Custo direto |
| Disks | Cobranças dos discos (SO e dados) ligados à VM | Custo direto |
| Public IP | Cobranças dos IPs públicos das NICs da VM | Custo direto |
| Reservation (amortized) | Compra mensal da ordem de reserva (`BilledCost` da linha Purchase) × horas da VM cobertas pela ordem ÷ total de horas cobertas pela ordem no mês. Inclui as horas não usadas da reserva | Rateio por uso medido |
| Backup - protected instance | Meter "Protected Instances" do vault dividido **igualmente** entre as VMs mapeadas ao vault | **Rateio por critério** |
| Backup - storage | Demais meters do vault, **proporcionais ao GB de disco provisionado** da VM. É uma aproximação: o export não traz o volume de backup por VM | **Rateio por critério** |
| Backup - restore points | Coleção `azurebackup_<vm>_<id>`, casada pelo nome da VM | Custo direto |
| ASR - replica disks | Disco `<disco de origem>-ASRReplica` na subscription Disaster Recovery | Custo direto |
| ASR - vault license | Meter "VM Replicated to Azure" dividido **igualmente** entre as VMs com réplica | **Rateio por critério** |

Nas categorias de rateio por critério, o **total** da categoria é exato (é o custo real do vault). O critério só decide como esse total é dividido entre as VMs. A tela e o CSV identificam essas categorias.

A tela e o CSV estão em inglês, como os outros dashboards. Natureza: custo direto = **Direct**, rateio por uso medido = **Usage-based**, rateio por critério = **Allocation rule**. Cobertura: Completo = `Full`, Parcial = `Partial`, Snapshot posterior ao mês = `LaterSnapshot`. Não alocado = **Unallocated**; diferença = **Difference** (**Reconciled** quando está dentro de US$ 0,01).

**Por que a reserva precisa de regra própria:** nos exports, o uso coberto por reserva vem com `EffectiveCost = 0`, ou seja, sem amortização. O custo da reserva só aparece nas linhas de compra (`Purchase`), que vêm no export `swmintl-focus-cost`. As compras são cobradas na data de aniversário de cada ordem, não no dia 1. Esse é um dos motivos para mostrar só meses fechados.

**Ordens de reserva com uso e sem compra no mês:** a ordem cobriu horas de VMs, mas a compra não foi cobrada no mês. Casos vistos: a reserva terminou e as últimas horas caíram depois da última cobrança; ou a reserva (escopo *Shared*) é paga por uma subscription fora dos 5 exports, e então nenhuma compra aparece em mês nenhum. Nenhum custo é estimado para essas ordens: as VMs cobertas ficam mais baratas do que custam. Elas aparecem como **alerta** no Summary.

## Não alocado: motivos

| Motivo | Conteúdo |
|---|---|
| Shared / non-VM service | Serviços compartilhados ou que não são VM (Bastion, storage accounts, VPN, Defender, Log Analytics etc.) |
| VM not in inventory | VM cobrada, mas fora das subscriptions do relatório ou já removida |
| DR/restore test VM | VM na subscription Disaster Recovery (testes) |
| Disk not attached to an inventoried VM (orphan?) | Disco sem VM no inventário do mês |
| ASR test failover disk / ASR disk (seed/test) | Discos de teste ou de seed do ASR |
| Vault with no mapped VMs | Vault sem VM mapeada no mês (dados retidos ou proteção parada) |
| Restore points of VM not in inventory | Restore points de VM fora do inventário |
| Reservation share of VM not in inventory | Parte da reserva usada por VM fora do inventário |
| Reservation with no usage in month | Compra de reserva sem nenhuma hora coberta no mês |
| ASR license with no replicated VM in inventory | Licença ASR num mês sem VM replicada no inventário |
| Purchase not related to a reservation | Compras que não são de reserva (por exemplo, Marketplace) |
| Ambiguous VM name | Custo casado pelo nome da VM quando duas VMs têm o mesmo nome |

## Diferenças em relação ao VMInventory

Todas as diferenças servem para que nenhum custo desapareça. Nos dados de ago–nov/2026 nenhuma delas ocorreu: o resultado é idêntico ao do script (teste de paridade).

1. **Licença ASR sem VM replicada:** o script marcava o custo como usado e ele sumia do relatório. Aqui ele vai para "ASR license with no replicated VM in inventory".
2. **Compras que não são de reserva:** o script as descartava. Aqui elas vão para "Purchase not related to a reservation", pelo `BilledCost`.
3. **Linhas com categoria, meter ou nome vazio:** o script as descartava ao agrupar. Aqui elas são mantidas.
4. **Item de backup duplicado no mesmo vault:** conta uma vez.
5. **Nome de VM ambíguo:** não é atribuído por suposição; vai para Unallocated.
6. **Chave da VM:** o FinOps usa o ResourceId da VM. O nome só é usado para restore points e para itens de backup sem `SourceResourceId`.
7. **Total faturado:** a carga do FinOps descarta linhas idênticas nos campos do `RowHash`. Em nov/2026 foram 61 linhas, US$ 24,00 de Microsoft Copilot Studio, que não é custo de VM. O "Total faturado" do dashboard é o da `CostFact`, igual ao dos outros dashboards do FinOps, e fica abaixo do Excel nesse valor. A alocação por VM não é afetada.

## Exportação CSV

- `Cost_per_VM_<yyyy-MM>.csv`, pelo botão *Export CSV* da tabela Cost_per_VM. O resumo do mês (`VM_Cost_Summary_<yyyy-MM>.csv`) não tem botão na tela; continua disponível pela API (`/api/v1/vm-costs/summary/export.csv?billingPeriod=AAAAMM`).
- UTF-8 com BOM, separador `,` e ponto decimal (padrão en-US, como os dashboards): abre direto no Excel em inglês. Num Excel em pt-BR, use *Dados > De Texto/CSV* e escolha a origem *Inglês (Estados Unidos)*.
- Valores com 6 casas decimais, como no Excel do VMInventory.
- O CSV da Cost_per_VM respeita os filtros da tela.
