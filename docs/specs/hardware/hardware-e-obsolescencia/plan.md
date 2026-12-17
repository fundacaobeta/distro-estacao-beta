# Plano — hardware/hardware-e-obsolescencia

## 1. Arquitetura
```
inventário das estações (gestao/inventario-auditoria-lgpd)
        │ RAM, CPU (nível v1/v2/v3), disco, TPM, firmware, GPU, SMART
        ▼
regra de classificação (piso da edição + prazo de suporte dos componentes)
        ▼
Pleno | Estendido | Fim de vida ──> oferta de kit SSD ──> recondicionamento ou descarte
        ▲
lista de certificação (Certificada / Compatível / Não recomendada) ──> regra de seleção do instalador
        ▲
laboratório (máquinas reais) + dados de compras (pesquisa/compras/) + lista de periféricos
```
A regra de classificação é um arquivo declarativo lido pelo agente do inventário e pelo instalador. O agente de IA gera as tabelas, roda a regra, atualiza a lista de certificação a partir dos resultados do laboratório e abre pull requests. As pessoas compram as máquinas de teste, testam no equipamento físico, aprovam a certificação e tratam fornecedores e jurídico.

## 2. Componentes escolhidos e licenças
| Função | Componente | Licença | Observação |
|---|---|---|---|
| Atualização de firmware | fwupd e LVFS | LGPL-2.1 | Requisito do fornecedor: firmware no LVFS |
| Coleta de hardware | osquery (já escolhido para o Fleet) e `hwinfo`/`lscpu`/`smartctl` em script | Apache-2.0/GPL-2.0 (osquery duplo), GPL | Reaproveita o agente do inventário; nada novo residente |
| Nível de CPU | `ld.so --help` (linhas "x86-64-v2/v3 (supported, searched)") | GPL/LGPL | Mesmo método do laboratório |
| Teste de periféricos | CUPS/IPP Everywhere, SANE, `pcsc-lite` | Apache-2.0, GPL | Matriz modelo × base |
| Apagamento seguro | `nvme-cli` (sanitize), `hdparm` (ATA secure erase), `shred` para casos sem suporte | GPL, BSD | Gera certificado em texto assinado |
| Dados de compras | scripts em `pesquisa/compras/` | licença do repositório | Ver spec laboratorio/laboratorio-e-benchmarks |
| Lista de certificação | arquivos YAML versionados e página estática | licença do repositório | Sem serviço novo |

## 3. Contratos
- **Regra de classificação** (`hardware/classificacao.yaml`): `edicao`, `piso` (`ram_mib`, `cpu_nivel`, `disco`, `firmware`, `gpu`), `fim_de_vida_se` (lista de condições), `suporte_ate` (por geração de CPU, GPU e navegador). Saída: `{"maquina": "<id>", "classe": "pleno|estendido|fim_de_vida", "edicao": "...", "motivos": [...]}` em JSONL. O inventário e a edição são donos dos campos de entrada (gestao/inventario-auditoria-lgpd e estacao/edicoes-e-ambiente-grafico).
- **Registro de certificação** (`hardware/certificacao/<fabricante>-<modelo>.yaml`): `modelo`, `perfil`, `nivel`, `data`, `versao_estacao`, `edicao_recomendada`, `lvfs`, `testes` (mapa teste → passou/falhou/não testado), `observacoes`.
- **Matriz de periféricos** (`hardware/perifericos.yaml`): `modelo`, `tipo`, `status` (suportado, convivência em máquina Windows, não suportado), `entrega_driver` (imagem, servidor de impressão, camada), `base_testada`.
- **Certificado de apagamento:** texto com número de série, método, data, responsável e hash. Dado pessoal fica fora.
- **Dados de compras:** contrato em `pesquisa/compras/` descrito na spec laboratorio/laboratorio-e-benchmarks, que é a dona. Esta spec só consome `registros_normalizados.json`.
- **Aviso de fim de suporte:** mensagem gerada com 12 meses de antecedência, entregue pelo BETA Control.

- **`beta.hardware/v1`** (`ferramentas/inventario/capturar-hardware/esquema/beta.hardware.v1.schema.json`): captura de uma máquina Windows para decidir o teste com pendrive. Traz CPU e nível x86-64, firmware UEFI ou BIOS, Secure Boot, TPM, BitLocker, virtualização, discos, vídeo, USB e um bloco de recomendações. Não coleta hostname, usuário, MAC, IP, número de série nem programas. Campos não previstos são rejeitados. É diferente do inventário de parque do `coletar.ps1`.

## 4. Decisões
- ADR `docs/adr/estacao/edicoes-lite-comum-escolar.md`: Lite, Comum e Escolar, 2 GB, 64 bits. O piso da Escolar é o do desktop que ela usar.
- ADR `docs/adr/estacao/base-da-distro.md` (Proposto): o nível de CPU mínimo depende da base escolhida pelo laboratório.
- ADR `docs/adr/produto/equipe-ia-e-comunidade.md`: automação máxima e testes físicos por pessoas.
- Escolha local: classificação por piso e suporte de componentes, não por idade (sugestão de #24 P3, a ratificar). Máquina de 2017 com SSD pode valer mais que uma de 2021 com 4 GB.
- Escolha local: nada é desenvolvido para hardware além de scripts e arquivos de dados.
- Escolha local: o catálogo inicial parte de três perfis e da lista de modelos mais comprados na #36 (sugestão de #23 P2, a ratificar).

## 5. Riscos e mitigação
| Risco | Mitigação |
|---|---|
| Os dados de compras não medem o parque instalado | Levantamento em dois órgãos (R12) e inventário do piloto antes de afirmar números do parque |
| CPU e TPM inferidos pelo ano de compra | Medir o nível de CPU na máquina; usar a compra só como indício |
| Anos 2015–2018 com RAM ilegível | Citar o percentual sem informação em toda tabela |
| Poucas máquinas de teste | Reaproveitar as 36 de Betim do laboratório e as ondas sorteadas da homologação Alpha, que cobre a prefeitura inteira; pedir doações à comunidade |
| Driver de impressora quebra a atualização em base imutável | Embutir driver na imagem ou usar servidor de impressão central |
| Hardware recondicionado afeta a marca | Selo, garantia menor e teste prévio |
| Firmware sem LVFS | Exigir publicação em contrato ou marcar "atualizar à mão" |
| Escopo de periféricos cresce sem fim | Prioridade: impressora e token; o resto por convivência |
| Chromebook não aceita outro firmware | Teste de firmware em XE310XDA e Positivo antes de prometer |

## 6. Estratégia de teste
- **Regra:** testes unitários com casos de máquina (2 GB v1 HDD, 4 GB v2 SSD, 8 GB v3, sem TPM) e saída esperada.
- **Inventário real:** rodar a regra no inventário de Betim e revisar por amostra as 20 máquinas de fronteira entre classes.
- **Certificação:** cada teste de R5 por modelo, em máquina física, com registro em YAML.
- **SSD:** medir boot e abertura antes e depois na mesma máquina (laboratório L6).
- **Periféricos:** matriz modelo × base com impressão de página de teste.
- **Apagamento:** verificar leitura do disco após a rotina em máquina de sacrifício.
- **Dados de compras:** conferir os totais da análise contra a #36 (2.842 itens legados, 15.740 registros, 12.572 editais).
