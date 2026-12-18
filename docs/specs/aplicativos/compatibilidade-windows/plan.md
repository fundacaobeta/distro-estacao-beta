# Plano — aplicativos/compatibilidade-windows

## 1. Arquitetura
- **Escada:** o fluxo de decisão fica na estação (serviço local `beta-compat`) e na loja interna. Ele lê a `compat-db` e escolhe o degrau mais baixo que seja "suportado e válido" e que o hardware aguente.
- **Degrau 0 e 1 (nativo e web):** pacote do repositório da Beta ou web app no Chromium gerenciado (`estacao/navegador-gerenciado`). Java por OpenWebStart ou IcedTea-Web.
- **Degrau 2 (Wine):** pipeline próprio de Wine (11 ou 12 estável), com um prefixo por aplicativo e receita versionada, criado pelo agente de gestão. A escolha entre Bottles e receita própria sai da PoC. A regra é manter o mínimo de manutenção.
- **Degrau 3 (ReactOS):** laboratório em estágio alfa. VM KVM de laboratório, sem rede, fora de qualquer perfil. A Beta só acompanha as versões e testa internamente; não abre issues nem faz contato com o projeto (decisão do dono).
- **Degrau 4 (convivência):** máquinas que não serão migradas continuam em Windows e são gerenciadas pelo BETA Control (`gestao/beta-control-uem`, UEM de 5 plataformas). Elas entram no inventário e na política. **Não há Windows remoto nem VM.**
- **compat-db:** repositório Git com um arquivo por aplicativo, validado por esquema, empacotado e assinado pelo pipeline de `seguranca/cadeia-de-software-segura`, com espelho por órgão.
- **Exec Guard adaptado:** intercepta `.exe` e `.msi`, consulta a `compat-db` e mostra o fluxo guiado (nativo, alternativa, Wine ou manter na máquina Windows em convivência).
- **Convivência com Office na nuvem:** política do Chromium em `/etc/chromium/policies/managed/` (a confirmar no teste), instalada pelo BETA Control, por órgão.
- **Matriz pública:** gerada a partir da `compat-db` (sistema, versão, status, degrau, evidência, data).

## 2. Componentes escolhidos e licenças
| Componente | Função | Licença | Observação |
|---|---|---|---|
| Wine (pipeline próprio) | Degrau 2 | LGPL-2.1+ | Debian 13 traz Wine 10.0, então o pipeline é próprio |
| Bottles (opcional) | Prefixo por app | GPL-3.0 | Só se a PoC mostrar ganho; senão receita própria |
| Winetricks | Receitas em prefixo | LGPL-2.1+ | Só por receita versionada |
| ReactOS 0.4.16 | Laboratório | GPL-2.0+ | Alfa, sala limpa declarada pelo projeto |
| QEMU/KVM | VM de laboratório (ReactOS) | GPL-2.0 | Só laboratório, nunca em estação de produção |
| OpenWebStart / IcedTea-Web | Java Web Start | GPL-2.0 com exceção | Para sistemas Java do piloto |
| Zorin Exec Guard e base | Detecção de `.exe` | GPL-3.0+ e GPL-2.0 | Reuso permitido com a licença. Parecer jurídico sobre reuso fica pendente |
| Chromium, política `WebAppInstallForceList` | Web apps M365 e Google | BSD-3-Clause | Padrão do ADR |
| pcscd, OpenSC | Token | BSD e LGPL-2.1 | Homologação em `aplicativos/certificados-e-assinatura` |
| CodeWeavers CrossOver | Suporte pago opcional | Proprietária | Fora do núcleo. O órgão contrata se quiser |

## 3. Contratos
- **Registro `compat-db`** (um arquivo YAML por aplicativo e versão):
  `id`, `nome`, `fornecedor`, `categoria`, `identificadores` (nome do instalador, `sha256`, `msi_product_code`, assinatura de código), `degrau_recomendado`, `degraus_alternativos`, `receita` (runner e versão, dependências, fontes, token), `requisitos_minimos` (RAM, CPU), `exige_licenca_windows`, `evidencia` (link, data, quem testou), `dono`, `validade`.
- **Matriz de portais** (#34): `portal`, `orgao_tipo`, `navegador`, `certificado` (A1 ou A3), `java`, `formato_envio`, `status`, `ultimo_teste`, `prazo_critico`.
- **Perfil por órgão:** o inventário de sistemas do município é lido pelo instalador. O formato do perfil pertence a `estacao/instalador-e-provisionamento`, e este plano só fornece a lista de degraus a pré-instalar.
- **Telemetria de compatibilidade:** opt-in e conforme LGPD, sob `gestao/inventario-auditoria-lgpd`. O contrato de coleta é dessa spec.
- **Política Chromium:** arquivo JSON com `WebAppInstallForceList` por órgão, gerado a partir de uma lista com dono.

## 4. Decisões
- ADRs: `docs/adr/aplicativos/compatibilidade-windows-wine.md` (Wine sempre, ReactOS em laboratório alfa e sem Windows remoto, todos aceitos; a decisão nova do dono de **não usar Windows remoto nem VM** deve ser refletida na ADR), `docs/adr/estacao/chromium-navegador-padrao.md`, `docs/adr/estacao/nenhuma-instalacao-sem-ti.md`, `docs/adr/aplicativos/escritorio-somente-artcraft.md`, `docs/adr/produto/custo-zero-de-licenca.md`, `docs/adr/produto/desenvolver-o-minimo.md`, `docs/adr/produto/equipe-ia-e-comunidade.md`.
- **Escolhas locais:**
  1. Prefixo Wine por aplicativo, com receita versionada, é a unidade de suporte.
  2. A matriz é a única base de promessa comercial.
  3. Para Office, o fluxo nunca recomenda Wine, nem LibreOffice. A ordem é app ArtCraft, depois Office web quando o órgão tem contrato.
  4. A `compat-db` começa com os 5 fornecedores citados e tem contribuição aberta depois, com revisão e assinatura da Fundação (sugestão de #37, P4, em aberto).
  5. Aplicativo cuja instalação exija driver de kernel não entra no degrau 2.
  6. Windows remoto e VM ficam de fora por decisão do dono. Onde o Wine não resolve, vale a convivência com a máquina Windows gerenciada pelo BETA Control.
  7. Se a base escolhida em `estacao/base-e-build` for imutável, o Wine entra como camada OCI ou como Flatpak do pipeline. A escolha depende de `docs/adr/estacao/imutavel-preferido.md` (Aceito (delegado)).
  8. Reaproveitar antes de escrever: a primeira versão do `beta-compat` adapta o Exec Guard em vez de criar do zero.

## 5. Riscos e mitigação
| Risco | Mitigação |
|---|---|
| Wine regride a cada versão | Versão fixada, revalidação por versão, matriz com data |
| Aplicativos de 32 bits e prefixos antigos com WoW64 | Testar prefixos novos no Wine 11, refazer receitas |
| Token dentro do Wine é o ponto mais frágil | Preferir caminho nativo e testar modelo a modelo (hipótese a validar) |
| Mantenedor único da matriz | Contribuição aberta com revisão. A IA faz a rodada de teste, a pessoa aprova |
| Fornecedor sem suporte a Linux e aplicativo sem caminho no Wine | O aplicativo fica na máquina Windows em convivência, gerenciada pelo BETA Control. [humano] negociação com fornecedor ou pressão via consórcio |
| Sistema depende do modo IE do Edge até 2029 | Mapear no inventário, migrar com o fornecedor ou manter na máquina Windows em convivência |
| Reuso do Exec Guard (GPL-3.0+) | Parecer jurídico antes de copiar código. Estudar e reimplementar é alternativa |
| Segurança do ReactOS desconhecida e projeto em alfa | Sem rede, só laboratório. Acompanhar as versões, sem contato com o projeto |
| Matriz com requisito de portal desatualizado | Teste antes de cada prazo crítico |

## 6. Estratégia de teste
- **Wine:** 10 aplicativos reais (portais, sistemas dos 5 fornecedores, assinador, leitor de token) em 3 máquinas (4 GB, 8 GB e nova), com roteiro de tarefas reais.
- **ReactOS:** os mesmos 10 em KVM, sem rede.
- **Token:** 3 modelos em modo nativo e em Wine.
- **Detecção:** `.exe` sem registro bloqueado, `.exe` do Office leva ao app ArtCraft.
- **Política Chromium:** três web apps em Plasma e Xfce.
- **Macros VBA:** inventário no piloto e teste de cada macro no app que a recebe.
- **Portais:** roteiro por portal antes do prazo, com evidência de tela e de log.
- **CI da matriz:** esquema, assinatura, links de evidência vivos e validade.
