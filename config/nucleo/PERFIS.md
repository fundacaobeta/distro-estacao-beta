# Perfis de uso e módulos do núcleo Beta

Arquivo gerado por `config/ferramentas/gerar_doc_perfis.py` a partir de `perfis.yaml`. Não edite à mão.

O instalador pergunta o uso da máquina e aplica o **perfil** ([estacao/instalador-pergunta-o-uso](../../docs/adr/estacao/instalador-pergunta-o-uso.md)). Os **módulos** somam periféricos, apps e regras ao perfil. Uma prefeitura pode criar perfis próprios no `tenant.yaml`, mas não pode afrouxar as travas do núcleo.

**Total:** 39 perfis e 28 módulos. **Esferas:** M = municipal, E = estadual e F = federal.

## Administração e gestão

| Perfil | Para quê | Edição | RAM mín. | GPU | Sessão | Dados | Rede | 24x7 | Esferas | Módulos |
|---|---|---|---|---|---|---|---|---|---|---|
| `administrativo` | Trabalho de escritorio e atendimento interno. | comum | 4 GB | integrada | pessoal | comum | padrao |  | MEF | assinador |
| `atendimento-cidadao` | Balcao de atendimento ao cidadao, com ficha de atendimento, impressao e documentos. | comum | 4 GB | integrada | compartilhada | sensivel | padrao |  | MEF | impressora-termica, leitor-codigo-barras, camera-documentos, troca-rapida-usuario, dados-sensiveis |
| `portaria` | Maquina de recepcao e portaria, uso simples. | lite | 2 GB | integrada | compartilhada | comum | restrita |  | MEF | impressora-termica, impressora-etiqueta, leitor-codigo-barras, leitor-biometrico, camera-documentos |
| `protocolo-arquivo` | Protocolo, arquivo e digitalizacao de documentos em lote. | comum | 8 GB | integrada | pessoal | sensivel | padrao |  | MEF | scanner-producao, leitor-codigo-barras, impressora-etiqueta, assinador |
| `financeiro-contabil` | Tesouraria, contabilidade, orcamento e prestacao de contas (SICONFI, SIAFIC). | comum | 8 GB | integrada | pessoal | sensivel | restrita |  | MEF | token-icp, assinador |
| `fiscal-tributario` | Fazenda, fiscalizacao tributaria, ISS, IPTU e nota fiscal. | comum | 8 GB | integrada | pessoal | sigiloso | restrita |  | MEF | token-icp, assinador, dados-sigilosos |
| `compras-licitacao` | Compras, pregao eletronico, contratos e PNCP. | comum | 4 GB | integrada | pessoal | comum | padrao |  | MEF | token-icp, assinador |
| `rh-folha` | Recursos humanos, folha de pagamento e eSocial. | comum | 8 GB | integrada | pessoal | sensivel | restrita |  | MEF | token-icp, assinador, dados-sensiveis |
| `juridico-procuradoria` | Procuradoria, assessoria juridica e processo judicial eletronico. | comum | 8 GB | integrada | pessoal | sigiloso | padrao |  | MEF | token-icp, assinador, multimonitor |
| `gabinete` | Gabinete do prefeito, governador ou secretario. | comum | 8 GB | integrada | pessoal | sigiloso | restrita |  | MEF | token-icp, assinador, videoconferencia |
| `central-atendimento` | Ouvidoria e central telefonica (156, 0800). | lite | 4 GB | integrada | compartilhada | sensivel | padrao |  | MEF | softphone-headset, troca-rapida-usuario, dados-sensiveis |
| `sala-reuniao` | Sala de reuniao e videoconferencia. | comum | 8 GB | integrada | compartilhada | comum | padrao |  | MEF | videoconferencia, multimonitor |

## Engenharia, obras e território

| Perfil | Para quê | Edição | RAM mín. | GPU | Sessão | Dados | Rede | 24x7 | Esferas | Módulos |
|---|---|---|---|---|---|---|---|---|---|---|
| `engenharia-cad` | Engenharia, arquitetura, obras e projeto em CAD. | workstation | 16 GB | dedicada | pessoal | comum | padrao |  | MEF | plotter, multimonitor, assinador |
| `geoprocessamento` | Geoprocessamento, cadastro territorial, meio ambiente e planejamento urbano. | workstation | 16 GB | dedicada | pessoal | comum | padrao |  | MEF | plotter, multimonitor, gps-campo |
| `fiscalizacao-campo` | Fiscalizacao de obras, posturas, vigilancia sanitaria, defesa civil e extensao rural em campo. | comum | 8 GB | integrada | pessoal | sensivel | padrao |  | MEF | campo-offline, gps-campo, camera-documentos, impressora-termica |

## Saúde

| Perfil | Para quê | Edição | RAM mín. | GPU | Sessão | Dados | Rede | 24x7 | Esferas | Módulos |
|---|---|---|---|---|---|---|---|---|---|---|
| `saude` | Unidade basica de saude (UBS), com prontuario e sistemas assistenciais. | comum | 4 GB | integrada | compartilhada | sensivel | restrita |  | ME | troca-rapida-usuario, impressora-etiqueta, leitor-codigo-barras, token-icp, dados-sensiveis |
| `hospital-assistencial` | Hospital e UPA: posto de enfermagem, beira-leito, prescricao e prontuario. | comum | 4 GB | integrada | compartilhada | sensivel | restrita | sim | MEF | troca-rapida-usuario, impressora-etiqueta, leitor-codigo-barras, token-icp, dados-sensiveis |
| `hospital-imagem` | Diagnostico por imagem: laudo de raio-X, tomografia e ressonancia (PACS). | comum | 16 GB | dedicada | pessoal | sensivel | restrita | sim | MEF | dicom, multimonitor, token-icp, assinador, dados-sensiveis |
| `laboratorio-clinico` | Laboratorio de analises clinicas e coleta. | comum | 4 GB | integrada | compartilhada | sensivel | restrita | sim | MEF | impressora-etiqueta, leitor-codigo-barras, troca-rapida-usuario, dados-sensiveis |
| `farmacia-almoxarifado` | Farmacia, almoxarifado e controle de estoque. | lite | 4 GB | integrada | compartilhada | sensivel | restrita |  | MEF | leitor-codigo-barras, impressora-etiqueta, troca-rapida-usuario |
| `regulacao-samu` | Central de regulacao, SAMU e despacho de emergencia. | comum | 8 GB | integrada | compartilhada | sensivel | restrita | sim | ME | multimonitor, softphone-headset, troca-rapida-usuario, dados-sensiveis |

## Assistência social

| Perfil | Para quê | Edição | RAM mín. | GPU | Sessão | Dados | Rede | 24x7 | Esferas | Módulos |
|---|---|---|---|---|---|---|---|---|---|---|
| `assistencia-social` | CRAS, CREAS e Cadastro Unico. | comum | 4 GB | integrada | pessoal | sensivel | restrita |  | ME | camera-documentos, assinador, dados-sensiveis |

## Educação

| Perfil | Para quê | Edição | RAM mín. | GPU | Sessão | Dados | Rede | 24x7 | Esferas | Módulos |
|---|---|---|---|---|---|---|---|---|---|---|
| `escola` | Sala de aula e laboratorio de informatica. | escolar | 2 GB | integrada | efemera | sensivel | restrita |  | MEF | sessao-efemera, dados-sensiveis |
| `escola-professor` | Notebook ou mesa do professor, com projetor. | escolar | 4 GB | integrada | pessoal | sensivel | padrao |  | MEF | videoconferencia |
| `escola-secretaria` | Secretaria escolar: matricula, diario e Educacenso. | comum | 4 GB | integrada | pessoal | sensivel | restrita |  | MEF | assinador, dados-sensiveis |
| `biblioteca-telecentro` | Biblioteca, telecentro e acesso publico a internet. | lite | 2 GB | integrada | efemera | comum | restrita |  | ME | sessao-efemera, acesso-publico |

## Cultura, comunicação e criação

| Perfil | Para quê | Edição | RAM mín. | GPU | Sessão | Dados | Rede | 24x7 | Esferas | Módulos |
|---|---|---|---|---|---|---|---|---|---|---|
| `arte` | Design, comunicacao e mesa digitalizadora. | comum | 8 GB | integrada | pessoal | comum | padrao |  | MEF | mesa-digitalizadora |
| `audiovisual` | Video, audio, fotografia e transmissao (comunicacao, TV e radio publicas). | workstation | 16 GB | dedicada | pessoal | comum | padrao |  | MEF | multimonitor, mesa-digitalizadora |
| `maker-fablab` | Laboratorio maker, oficina e fab lab: impressao 3D, corte a laser, CNC e bordado. | comum | 8 GB | integrada | compartilhada | comum | padrao |  | MEF | impressora-3d, corte-laser-cnc, mesa-digitalizadora |

## Segurança pública e trânsito

| Perfil | Para quê | Edição | RAM mín. | GPU | Sessão | Dados | Rede | 24x7 | Esferas | Módulos |
|---|---|---|---|---|---|---|---|---|---|---|
| `seguranca-cftv` | Guarda municipal, centro de controle e videomonitoramento. | comum | 16 GB | dedicada | compartilhada | sigiloso | restrita | sim | MEF | cftv, multimonitor, softphone-headset, dados-sigilosos |
| `transito` | Transito, transporte e fiscalizacao de vias. | comum | 4 GB | integrada | pessoal | sensivel | restrita |  | ME | token-icp, impressora-termica, campo-offline |

## Legislativo e controle

| Perfil | Para quê | Edição | RAM mín. | GPU | Sessão | Dados | Rede | 24x7 | Esferas | Módulos |
|---|---|---|---|---|---|---|---|---|---|---|
| `legislativo-plenario` | Camara ou assembleia: plenario, votacao e painel. | comum | 4 GB | integrada | pessoal | comum | restrita |  | MEF | leitor-biometrico, assinador, multimonitor |
| `controle-auditoria` | Controladoria, auditoria interna e tribunal de contas. | comum | 8 GB | integrada | pessoal | sigiloso | restrita |  | MEF | token-icp, assinador, multimonitor, dados-sigilosos |

## Tecnologia

| Perfil | Para quê | Edição | RAM mín. | GPU | Sessão | Dados | Rede | 24x7 | Esferas | Módulos |
|---|---|---|---|---|---|---|---|---|---|---|
| `ti-suporte` | Equipe de TI e suporte tecnico. | comum | 8 GB | integrada | pessoal | sigiloso | padrao |  | MEF | ferramentas-ti, multimonitor |
| `desenvolvimento` | Desenvolvimento de software e dados, com conteineres. | workstation | 16 GB | integrada | pessoal | comum | padrao |  | MEF | desenvolvimento, multimonitor |
| `dados-bi` | Analise de dados, indicadores e paineis de gestao. | comum | 16 GB | integrada | pessoal | sensivel | padrao |  | MEF | multimonitor, dados-sensiveis |

## Uso especial

| Perfil | Para quê | Edição | RAM mín. | GPU | Sessão | Dados | Rede | 24x7 | Esferas | Módulos |
|---|---|---|---|---|---|---|---|---|---|---|
| `quiosque` | Totem ou terminal de autoatendimento. | lite | 2 GB | integrada | quiosque | comum | restrita |  | MEF | acesso-publico, sessao-efemera, impressora-termica |
| `sinalizacao-digital` | Painel de chamada, TV de avisos e sinalizacao digital. | lite | 2 GB | integrada | quiosque | comum | restrita |  | MEF | sessao-efemera |
| `equipamento-legado` | Maquina presa a equipamento ou sistema Windows que nao migra (convivencia, kit Windows). | comum | 2 GB | integrada | compartilhada | comum | isolada |  | MEF | wine-legado |

## Módulos

| Módulo | O que faz | Perfis que usam |
|---|---|---|
| `token-icp` | Certificado ICP-Brasil em token A3 ou cartao (pcscd, OpenSC, drivers do fabricante). | 11 |
| `assinador` | Assinatura digital de documentos (assinador gov.br e ICP-Brasil). | 14 |
| `impressora-termica` | Impressora termica de cupom, ficha de atendimento ou comprovante. | 5 |
| `impressora-etiqueta` | Impressora de etiqueta e pulseira (ex.: Zebra, Elgin, Argox). | 6 |
| `leitor-codigo-barras` | Leitor de codigo de barras e QR Code. | 7 |
| `leitor-biometrico` | Leitor biometrico de digital. | 2 |
| `scanner-producao` | Digitalizacao em lote, com OCR (PdfCraft). | 1 |
| `camera-documentos` | Camera de documentos ou webcam para captura. | 4 |
| `mesa-digitalizadora` | Mesa digitalizadora com pressao (Wacom, Huion, XP-Pen). | 3 |
| `plotter` | Plotter e impressao de grandes formatos. | 2 |
| `multimonitor` | Dois ou mais monitores. | 13 |
| `softphone-headset` | Telefonia IP e headset (central de atendimento). | 3 |
| `videoconferencia` | Camera, microfone e caixa de som para reunioes. | 3 |
| `dicom` | Visualizacao de imagens medicas DICOM e monitor de diagnostico. | 1 |
| `gps-campo` | GPS, mapas offline e coleta em campo. | 2 |
| `impressora-3d` | Fatiador e impressora 3D. | 1 |
| `corte-laser-cnc` | Corte a laser, CNC e bordado. | 1 |
| `cftv` | Cliente de videomonitoramento (VMS) e decodificacao de video. | 1 |
| `sessao-efemera` | Sessao apagada ao sair; nada persiste na maquina. | 4 |
| `troca-rapida-usuario` | Troca rapida de usuario (cartao ou PIN) em estacao compartilhada. | 7 |
| `acesso-publico` | Uso pelo cidadao: navegacao restrita, sem login institucional. | 2 |
| `dados-sensiveis` | Dados pessoais sensiveis (saude, assistencia, criancas): criptografia, bloqueio de USB e auditoria reforcada. | 12 |
| `dados-sigilosos` | Informacao classificada (LAI, seguranca publica): rede restrita, sem nuvem publica. | 3 |
| `campo-offline` | Notebook de campo: operacao offline longa e sincronizacao posterior. | 2 |
| `wine-legado` | Aplicativo Windows homologado no Wine (compat-db). | 1 |
| `ferramentas-ti` | Ferramentas de administracao e suporte, com elevacao auditada. | 1 |
| `desenvolvimento` | Ferramentas de desenvolvimento em conteiner, com excecao controlada as travas. | 1 |
| `vscodium` | Editor VSCodium (MIT), sem marketplace de extensoes; opcional, ligado pela TI por maquina ou por tenant, inclusive no perfil desenvolvimento. | 0 |
