# Modelo de Termo de Referência: aquisição de estações de trabalho sem licença de sistema operacional proprietário

> **Aviso.** Este é um modelo técnico da Fundação Beta para a Estação Beta. Não é parecer jurídico, não substitui a análise da assessoria jurídica e do controle interno do órgão, e nenhuma cláusula foi validada por advogado. Os trechos que dependem de pessoa estão marcados com `[humano]`. Os campos `{{entre chaves}}` são preenchidos pelo órgão comprador.
>
> **Base dos números.** Pesquisa da issue #36 (coleta de 15/12/2026): em 2020–2026, 93% a 99% da quantidade comprada de computadores nos itens CATMAT pedia sistema operacional proprietário e 0,5% a 3% pedia "open source". Os códigos de item deste modelo foram consultados na API de dados abertos do Compras.gov.br em 15/12/2026 (ver `itens-catmat.csv` e `scripts/coletar_catmat.py`).

## 1. Objeto

Aquisição de {{quantidade}} microcomputadores (desktop) e/ou {{quantidade}} notebooks, novos, com garantia on-site, **sem licença de sistema operacional proprietário embutida no preço**, para uso nas estações de trabalho de {{órgão/prefeitura}}, conforme as especificações do item 4.

## 2. Justificativa da contratação

1. **Necessidade.** Renovar ou ampliar o parque de estações de trabalho de {{órgão}}, que usará sistema operacional livre gerenciado pela equipe de TI {{própria / terceirizada}}.
2. **Por que pedir equipamento sem licença proprietária.** A licença do Windows vem, nas compras comuns, embutida no preço da máquina (licença OEM). Quando o órgão já decidiu usar sistema livre, pagar essa licença é custo sem uso. O catálogo CATMAT já tem a característica "SISTEMA OPERACIONAL: OPEN SOURCE" nos itens de microcomputador e notebook, então a compra não exige item novo no catálogo.
3. **Por que exigir comprovação de compatibilidade.** Hardware que não aceita Linux bem (firmware travado, Secure Boot sem opção de chave própria, Wi-Fi sem driver) vira custo de suporte. Os requisitos do item 5 existem para evitar isso.
4. **Estudo técnico preliminar e alternativas.** `[humano]` O órgão deve anexar o estudo técnico preliminar (ETP) com as alternativas (manter parque atual, trocar só o armazenamento de HDD para SSD, comprar com SO proprietário) e a comparação de custo. Esta parte depende da realidade do órgão e não foi preenchida.

## 3. Descrição da solução

Estações de trabalho x86-64 com sistema operacional livre. O órgão instalará a imagem {{Estação Beta / outro sistema livre}} com sua própria equipe de TI ou por contrato separado. O fornecedor entrega o equipamento com sistema livre qualquer ou sem sistema (ver item 4.3) e **não pode** cobrar licença de sistema operacional proprietário.

## 4. Especificação mínima e itens CATMAT

### 4.1 Perfis de hardware por edição

A Estação Beta tem três edições (Lite, Comum e Escolar). O mínimo da edição para o parque antigo é de 2 GB de RAM e 64 bits. **Para compra nova**, os valores abaixo são mais altos, porque a máquina nova deve durar o ciclo de vida do contrato. Os valores de "recomendado" seguem a distribuição das compras de 2024–2026 (#36), em que mais de 8 GB de RAM representou 69% a 89% da quantidade.

| Requisito | Lite | Comum | Escolar |
|---|---|---|---|
| Quando usar | Tarefas leves de escritório, atendimento, portaria. Menor custo | Uso diário de escritório, planilhas grandes, várias abas | Laboratório e sala de aula; sessões efêmeras, filtro de DNS mais restrito `[humano]` o piso da Escolar ainda não foi definido pelo dono (spec `estacao/edicoes-e-ambiente-grafico`, pergunta em aberto) |
| RAM mínima | 4 GB | 8 GB | 8 GB (sugestão, ver nota) |
| Armazenamento | SSD de 120 GB ou mais (sem HDD mecânico como disco do sistema) | SSD de 256 GB ou mais | SSD de 256 GB ou mais |
| CPU | x86-64-v2 ou superior (64 bits, com SSE4.2 e POPCNT), 2 núcleos ou mais | x86-64-v2 ou superior, 4 núcleos ou mais | x86-64-v2 ou superior, 4 núcleos ou mais |
| TPM | 2.0, discreto ou de firmware (fTPM/PTT), ativo no firmware | idem | idem |
| Firmware | UEFI com Secure Boot que permita **cadastrar chave própria** (MOK via shim, ou chaves PK/KEK/db do órgão) e desligar o modo CSM | idem | idem |
| Linux | Compatibilidade comprovada (item 5.1) | idem | idem |
| Firmware atualizável | Dispositivos com atualização via LVFS/fwupd (item 5.2) | idem | idem |
| Rede | Ethernet 1 Gbps; Wi-Fi apenas com chipset de driver livre incluído no kernel Linux (para notebook) | idem | idem |
| Vídeo | GPU integrada Intel ou AMD com driver livre no kernel; evitar GPU NVIDIA dedicada | idem | idem |
| Garantia | 36 meses on-site, 12 meses para bateria do notebook `[humano]` conferir os prazos usuais do mercado | idem | idem |

Notas:
- A Lite para compra nova pede 4 GB porque é o mínimo que roda Chromium e o escritório com folga. No CATMAT, porém, o item "até 4 GB" só existe com HDD (ver 4.2). Por isso, na prática, a Lite com SSD é comprada pelo item da faixa "5 a 8 GB".
- **x86-64-v2:** é o nível exigido pelas bases candidatas (AlmaLinux 10 e Fedora). Praticamente todo processador x86 de 2009 em diante o atende. Mesmo assim, a máquina comprada deve ser conferida pelo teste do item 5.
- **Escolar:** a sugestão de 8 GB segue a Comum. `[humano]` o dono define o piso quando decidir a base gráfica da Escolar.
- O termo não nomeia fabricante, marca nem modelo. `[humano]` ver nota jurídica J4 sobre citar a "Estação Beta" nos testes.

### 4.2 Itens CATMAT sugeridos

Consulta feita em 15/12/2026 em `https://dadosabertos.compras.gov.br/modulo-material/4_consultarItemMaterial?codigoPdm=<PDM>&pagina=N` para os PDMs 6661, 8435, 6484, 13156 e 9726. Os 50 itens ativos com "SISTEMA OPERACIONAL: OPEN SOURCE" estão em `itens-catmat.csv`.

| PDM | Nome do PDM | Itens ativos | Com OPEN SOURCE | Observação |
|---|---|---|---|---|
| 6661 | MICROCOMPUTADOR | 170 | 33 | Principal para desktop |
| 8435 | NOTEBOOK | 100 | 17 | Principal para notebook |
| 6484 | (all-in-one) | 16 | 0 | Não há item com SO livre. Só "proprietário" |
| 13156 | MICROCOMPUTADOR NOTEBOOK | 0 | 0 | Item inativo, descrição incompleta. **Não usar** |
| 9726 | MICROCOMPUTADOR PESSOAL NOTEBOOK | 79 | 0 | Itens antigos (Pentium III e similares), sem característica de SO. **Não usar** |

Os PDMs 13156 e 9726 estavam no levantamento da #36, mas não servem para compra nova: o primeiro está inativo e o segundo só tem itens de especificação obsoleta.

As faixas do CATMAT são fixas (RAM: "até 4 GB", "5 a 8 GB", "superior a 8 GB"; SSD: "sem disco SSD", "32 a 100", "110 a 300", "superior a 500"; núcleos: "até 4", "4 a 8", "5 a 8", "superior a 8"). O item escolhido deve cair na faixa do mínimo desejado, e o termo de referência **eleva o mínimo no texto** (por exemplo, "RAM mínima de 8 GB" dentro da faixa "5 a 8 GB"). Todos os itens abaixo têm "SISTEMA OPERACIONAL: OPEN SOURCE" e `aplica_margem_preferencia = true` no catálogo, com exceção do item 640726 (fora da tabela abaixo), que não traz a informação.

**Desktop (PDM 6661), com SSD e sem HDD obrigatório ou com SSD como disco principal**

| Edição | Código do item | Resumo da descrição CATMAT |
|---|---|---|
| Comum | 471896 | RAM superior a 8 GB; 4 a 8 núcleos; HDD 1 TB e SSD 110 a 300 GB; monitor 21 a 29 pol; teclado e mouse; garantia superior a 36 meses; gabinete compacto |
| Comum / Lite | 471895 | RAM 4 a 8 GB; 4 a 8 núcleos; sem HDD, SSD 110 a 300; monitor 21 a 29 pol; teclado e mouse; garantia superior a 36 meses; gabinete ultracompacto |
| Comum, sem monitor | 451767 | RAM superior a 8 GB; até 4 núcleos; HDD 1 TB e SSD 110 a 300 GB; sem monitor; com teclado e mouse; garantia 36 meses |
| Lite, sem monitor | 451762 | RAM 5 a 8 GB; até 4 núcleos; HDD 1 TB e SSD 110 a 300 GB; sem monitor; com teclado e mouse; garantia 36 meses |
| Reaproveitando monitor, teclado e mouse | 451784 e 451780 | Igual a 451767 e 451762, sem teclado e mouse |
| Escolar | 471896 ou 451767 | Igual à Comum. Há também o 459932 (RAM superior a 8 GB, sem armazenamento, "sistema interativo com lousa digital") para sala com lousa, que não traz SSD na descrição |

Não há item de desktop com RAM "até 4 GB" e SSD. Os itens de até 4 GB (451709, 451710, 451711, 451758, 451760, 451777, 451778) só têm HDD. **Não recomendado** para a Estação Beta nova, porque o disco mecânico degrada a experiência e o tempo de vida útil do projeto. `[humano]` confirmar com a TI se algum caso de uso exige o item.

**Notebook (PDM 8435), com SSD**

| Edição | Código do item | Resumo da descrição CATMAT |
|---|---|---|
| Comum | 471842 | Tela até 14 pol; RAM superior a 8 GB; até 4 núcleos; sem HDD; SSD 110 a 300 GB; bateria até 4 células; garantia 36 meses |
| Lite e Comum | 451920 | Tela até 14 pol; RAM 5 a 8 GB; sem HDD; SSD 110 a 300 GB; garantia 36 meses |
| Comum, mais armazenamento | 451921 | Igual a 451920, com SSD superior a 500 GB |
| Tela maior | 451925 e 451926 | Tela superior a 14 pol; RAM 5 a 8 GB; sem HDD; SSD 110 a 300 GB (451925) ou superior a 500 GB (451926) |
| Lite, menor custo | 459992 | Tela até 14 pol; RAM 5 a 8 GB; sem HDD; SSD 32 a 100 GB. Atenção: o piso de 120 GB do item 4.1 não cabe nesta faixa, escolher só se o órgão aceitar o disco menor |
| Tela sensível ao toque | 459990 | Tela até 14 pol com toque; RAM 5 a 8 GB; sem HDD; SSD 110 a 300 GB |

Não há item de notebook "até 4 GB" com SSD (451913, 451915, 451922, 451923 e 458479 só têm HDD). Os itens 451915 e 451916 descrevem o HDD como "1 GB", provável erro de cadastro: não usar.

**Alternativa sem sistema operacional.** O CATMAT também tem, nos mesmos PDMs, itens "SISTEMA OPERACIONAL: SEM SISTEMA OPERACIONAL" (5 itens ativos em 6661 e 4 em 8435). Eles servem se o órgão preferir receber a máquina sem sistema algum. `[humano]` decidir entre "OPEN SOURCE" e "SEM SISTEMA OPERACIONAL": o primeiro costuma vir com um Linux ou FreeDOS de fábrica (o órgão reinstala), o segundo reduz o risco de o fornecedor cobrar por uma imagem sem valor, mas pode reduzir o número de propostas.

### 4.3 Sistema operacional entregue

- A máquina é entregue com sistema operacional livre (licença aprovada pela OSI ou FSF) **ou sem sistema operacional**, conforme o item CATMAT escolhido.
- **Vedado** instalar ou cobrar licença de sistema operacional proprietário. A proposta de preço deve declarar que não inclui licença de SO proprietário.
- A tecla de recuperação, a partição de recuperação do fabricante e a chave OEM embutida no firmware não podem impedir a instalação de outro sistema. `[humano]` conferir se o órgão quer exigir também a liberação do firmware (sem senha de supervisor aplicada pelo fabricante).

### 4.4 Quantidades e valor estimado

`[humano]` Quantidade, rateio por unidade e valor estimado são do órgão. Dois cuidados específicos desta compra:
- A pesquisa de preços deve usar propostas e atas de **itens sem licença proprietária**. Referências com Windows embutido superestimam o preço.
- Os itens "OPEN SOURCE" têm poucos registros de preço. A pesquisa pode precisar de cotações diretas com fornecedores.

## 5. Critérios de aceitação técnica

### 5.1 Compatibilidade com Linux comprovada

Antes da compra, o licitante apresenta **uma** das comprovações, para o modelo exato ofertado:
- certificação ou lista de hardware compatível de fabricante de distribuição Linux (por exemplo, programas de certificação de hardware de distribuições comerciais), ou
- declaração do fabricante do equipamento de que o modelo é suportado com Linux, com a versão do kernel e da distribuição testadas, ou
- relatório de compatibilidade público para o modelo (por exemplo, no Linux Hardware Probe) com o kernel {{versão mínima}} ou superior.

`[humano]` a assessoria jurídica deve conferir se citar exemplos de certificadores é aceitável ou se vira direcionamento (ver J4).

### 5.2 Firmware via LVFS

O fabricante do equipamento publica atualizações de firmware no Linux Vendor Firmware Service (LVFS), de modo que o `fwupd` consiga listar e instalar atualizações de UEFI, de dispositivos e de dbx do Secure Boot. O licitante indica o fabricante e o modelo, e a conferência é feita na lista de fornecedores e dispositivos do LVFS. Se o fabricante não publicar no LVFS, o equipamento é desclassificado, salvo se o órgão aceitar atualizações por outro meio documentado e aplicável em escala (script de ferramenta de gestão). `[humano]` o órgão decide se a regra é eliminatória.

### 5.3 Teste de aceitação com a imagem da Estação Beta

Amostra: uma unidade de cada modelo ofertado pelo vencedor, antes da compra total ({{prazo}} dias corridos), ou {{percentual}}% das unidades entregues, no recebimento. A imagem de teste é a imagem de referência da Estação Beta, edição {{Lite / Comum / Escolar}}, fornecida pelo órgão em mídia USB (versão {{versão}}, sha256 {{sha256}}).

O aceite exige **todos** os itens abaixo. Os comandos são sugestões de verificação para a equipe de TI; foram escolhidos para ferramentas padrão do Linux e **não foram executados em equipamento real** na elaboração deste modelo.

| # | Verificação | Como conferir (exemplo) | Aprovado quando |
|---|---|---|---|
| T1 | Boot do USB com Secure Boot ligado | Inicializar com o Secure Boot ativo; `mokutil --sb-state` | Sistema inicia e informa "SecureBoot enabled" |
| T2 | Cadastro de chave própria | Cadastrar a chave do órgão (MOK ou chave no firmware) e reiniciar | O sistema só assinado com a chave do órgão inicia. O firmware oferece a opção de cadastro sem ferramenta do fabricante |
| T3 | CPU x86-64-v2 | `/lib64/ld-linux-x86-64.so.2 --help \| grep 'x86-64-v2'` | Linha do nível mostra "(supported, searched)" |
| T4 | RAM e armazenamento | `free -m`, `lsblk -d -o NAME,ROTA,SIZE` | RAM e tamanho do SSD maiores ou iguais ao mínimo da edição e `ROTA` igual a 0 no disco do sistema |
| T5 | TPM 2.0 | `systemd-cryptenroll --tpm2-device=list` | Dispositivo TPM2 listado |
| T6 | Firmware via LVFS | `fwupdmgr get-devices` e `fwupdmgr get-updates` | Dispositivos de UEFI e de firmware reconhecidos, sem erro de acesso |
| T7 | Vídeo | Sessão gráfica em 1920x1080, vídeo de 5 minutos, `glxinfo -B` | Aceleração por driver livre, sem artefatos |
| T8 | Rede | Ethernet e Wi-Fi (notebook) ligados e com velocidade nominal; `ip link` | Interfaces ativas sem firmware proprietário não distribuível `[humano]` |
| T9 | Áudio, câmera, teclado, touchpad, portas USB e HDMI | Teste manual | Todos funcionam |
| T10 | Suspensão e retomada | Suspender e retomar 10 vezes | Retoma em todas as tentativas, sem perda de rede |
| T11 | Bateria (notebook) | Descarga em uso típico por 1 hora | Autonomia e indicador funcionando |
| T12 | Estabilidade | Teste de estresse de 60 minutos (`stress-ng`) e `dmesg` sem erros graves | Sem travamento, superaquecimento nem erro de firmware ou de disco |

Falhas nos itens T1 a T6 reprovam o modelo. As demais geram prazo para correção ({{dias}} dias) ou substituição.

### 5.4 Recebimento

Recebimento provisório com conferência de quantidade e de especificação. Recebimento definitivo após o teste da amostra. `[humano]` ver Lei 14.133, art. 140, e o fluxo do órgão.

## 6. Obrigações

- **Contratada:** entregar o equipamento conforme o item 4; informar o fabricante e o modelo; manter a garantia on-site; entregar os manuais e a lista de peças substituíveis; disponibilizar as atualizações de firmware no LVFS durante a garantia.
- **Contratante:** fornecer a imagem de teste e o acesso para o teste do item 5; instalar o sistema operacional após o recebimento definitivo; informar defeitos dentro do prazo de garantia.
- **Garantia:** 36 meses on-site, conforme o item CATMAT, com prazo de atendimento de {{prazo}} horas úteis. O desbloqueio, a reinstalação do sistema ou a troca do sistema operacional pelo órgão **não** anulam a garantia. `[humano]` essa cláusula deve constar expressamente.

## 7. Critério de julgamento e seleção do fornecedor

Menor preço por {{item / lote}}, em pregão eletrônico, com os requisitos do item 5 como habilitação técnica ou condição de aceitação. `[humano]` a escolha da modalidade, do critério de julgamento e da exigência de amostra pertence ao órgão.

## 8. Notas jurídicas `[humano]`

Estas notas são apontamentos para a assessoria jurídica. Não são parecer, e os dispositivos foram citados de memória, sem conferência do texto atualizado da lei neste ambiente (o portal do Planalto não respondeu na elaboração do modelo).

- **J1. Lei nº 14.133/2021.** O termo de referência segue os elementos do art. 6º, inciso XXIII, da Lei 14.133/2021 (definição do objeto, fundamentação, descrição da solução, requisitos, modelo de execução e de gestão do contrato, critérios de medição e de pagamento, forma de seleção do fornecedor, estimativas de valor e adequação orçamentária). Conferir inciso e redação vigente.
- **J2. Margem de preferência, art. 26.** Os itens CATMAT sugeridos trazem `aplica_margem_preferencia = true`. O art. 26 permite margem de preferência para bens manufaturados nacionais que atendam a normas técnicas brasileiras e, com limites maiores, para bens com desenvolvimento e inovação tecnológica no País. `[humano]` conferir percentuais, a regulamentação do órgão e se a margem se aplica a esta compra. Também conferir a legislação própria de bens de informática com tecnologia nacional (Lei 8.248/1991 e o decreto que a regulamenta) e a regra do próprio edital.
- **J3. Vedação de restrição indevida da competição.** A exigência de Secure Boot com chave própria, TPM 2.0, LVFS e compatibilidade com Linux são requisitos técnicos objetivos. Cada um deve ser justificado no ETP pelo uso real (criptografia de disco, atualização central de firmware, gestão de parque). `[humano]` verificar se algum requisito, na prática, deixa só um fabricante apto, o que seria restrição à competição.
- **J4. Indicação de marca e direcionamento.** O termo não cita marca nem modelo. O uso da imagem da Estação Beta no teste de aceitação (item 5.3) pode ser visto como indicação de solução específica. Alternativa: "imagem de referência fornecida pelo órgão, de distribuição Linux livre", com a Estação Beta apenas como exemplo. `[humano]` decidir a redação. A Lei 14.133 (art. 41, inciso I) trata das hipóteses em que indicar marca ou característica é permitido.
- **J5. Sistema operacional livre e contratação de suporte.** A compra de equipamento com SO livre não compra suporte nem a imagem. O suporte e a imagem são contratação separada, de natureza e valor próprios (por exemplo, contribuição à Fundação Beta, modelo comercial aberto). `[humano]` verificar se o órgão pode contratar o suporte por inexigibilidade ou dispensa, ou se precisa licitar.
- **J6. Licenças do software livre.** O sistema livre não gera custo de licença, mas o uso de componentes sob GPL, OFL e outras tem obrigações de aviso e de oferta do código-fonte. `[humano]` conferir na política de licenças da Fundação (`produto/politica-de-licencas-osi-fsf`).
- **J7. Garantia e remoção do sistema original.** Algumas garantias de fabricante dependem do sistema original. A cláusula do item 6 busca afastar isso. `[humano]` conferir se a exigência é compatível com o contrato do fabricante.
- **J8. Itens "OPEN SOURCE" e a Estação Beta.** Os itens do CATMAT descrevem a característica do sistema entregue de fábrica. A Estação Beta não precisa estar pré-instalada. `[humano]` confirmar com a assessoria que instalar outro sistema livre depois da entrega é compatível com a descrição do item.

## 9. Anexos

- `itens-catmat.csv`: 50 itens CATMAT ativos com "SISTEMA OPERACIONAL: OPEN SOURCE" (PDMs 6661 e 8435), com código do item, resumo da configuração, NCM e indicação de margem de preferência.
- `scripts/coletar_catmat.py`: script que refaz a consulta à API de dados abertos (`python3 scripts/coletar_catmat.py --saida itens-catmat.csv`). O catálogo muda, então refazer a consulta antes de cada licitação.

## 10. Pendências antes de usar

- `[humano]` Revisão pela assessoria jurídica (notas J1 a J8).
- `[humano]` Piso da edição Escolar.
- `[humano]` ETP, quantidades, estimativa de valor e adequação orçamentária do órgão.
- Os testes T1 a T12 e os valores mínimos de 4.1 não foram validados em máquina real. Validar com os modelos mais comprados (#36, homologação de hardware) antes da publicação do edital.
