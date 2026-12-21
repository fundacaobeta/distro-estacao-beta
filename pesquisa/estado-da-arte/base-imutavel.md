# Estado da arte: base imutável da Estação

Acesso às fontes em 21/12/2026. Escopo: a base da distro (`estacao/base-da-distro`, Proposto) e a preferência por imagem imutável (`estacao/imutavel-preferido`, Aceito delegado). O agente de estação é de outra frente e não entra aqui.

## Resultado em poucas linhas
- A direção está certa: imagem imutável gerada por CI (bootc) é o caminho mais ativo do ecossistema, e o repositório já constrói as três candidatas (`estacao/imagens/fedora-bootc`, `alma-atomic`, `debian`).
- **Desatualizado:** as imagens do Fedora fixam `fedora-bootc:43`. O Fedora 43 chegou ao fim de vida em 02/12/2026, antes desta revisão. Há `44` e `45` no registro. Ver ADR proposta `estacao/fedora-bootc-migrar-para-release-suportado` e `atualizacoes-propostas.md`.
- **Continua válido:** AlmaLinux 10 (suporte até 2035) e Debian 13 (suporte até 2030, com LTS estendido até 2035).
- A base final continua dependendo da medição de CPU e RAM do parque no laboratório de Betim. Esta pesquisa não decide a base.

## Versões e prazos

| Opção | Versão estável hoje | Fim de suporte | Fonte (acesso 21/12/2026) |
|---|---|---|---|
| Fedora (bootc) | 45 (03/11/2026); 44 (28/04/2026) | 45: 08/12/2027; 44: 02/06/2027; **43: 02/12/2026** | https://endoflife.date/api/fedora.json |
| AlmaLinux 10 | 10.3 (16/11/2026) | 31/05/2035 (segurança), 31/05/2030 (suporte ativo) | https://endoflife.date/api/almalinux.json |
| Debian 13 "Trixie" | 13.8 (21/11/2026) | 30/06/2030; estendido 30/06/2035 | https://endoflife.date/api/debian.json |
| bootc (ferramenta) | 1.17.7 (21/12/2026) | projeto ativo, lançamentos semanais | https://github.com/bootc-dev/bootc/releases/tag/v1.17.7 |
| ostree | 2026.7 (13/11/2026) | ativo | https://github.com/ostreedev/ostree/releases |
| rpm-ostree | 2026.3 (10/09/2026) | ativo | https://github.com/coreos/rpm-ostree/releases |

As etiquetas das imagens no registro conferem: `quay.io/fedora/fedora-bootc` tem 41 a 46 e `rawhide`; `quay.io/almalinuxorg/almalinux-bootc` tem `10`, `10.3`, `9` e `9.9` (consulta à API do quay.io em 21/12/2026).

## Opções

### Fedora bootc
- Saúde: Fedora Project, ciclo de cerca de 6 meses e suporte de cerca de 13 meses por versão. O bootc é desenvolvido na organização `bootc-dev`, com release em 21/12/2026.
- Custo de manutenção: exige trocar de versão a cada ano. É o preço da base mais nova (kernel e Plasma recentes, bom para hardware novo).
- Licença: componentes livres. A licença de cada pacote não foi reverificada nesta rodada.
- Risco: o ciclo curto contraria a "equipe mínima". Mitigação: pipeline de CI que reconstrói a cada versão.

### AlmaLinux bootc (Atomic)
- Saúde: AlmaLinux 10.3 de 16/11/2026, com o 9.9 na mesma data; suporte até 2035. Imagem oficial `almalinux-bootc` no quay.io.
- Vantagem: ciclo longo, compatível com RHEL, menos trocas de versão. A build x86-64-v2 atende CPUs mais velhas que o CentOS Stream 10 (que exige v3).
- Limite: pacotes de desktop e navegador vêm de repositórios adicionais (EPEL). Quais pacotes o repositório usa e de onde vêm: **não confirmado nesta rodada**.

### Debian 13 (bootc/ostree)
- Debian estável é a melhor aposta para CPU antiga (x86-64-v1), mas **não existe imagem bootc oficial do Debian**. O que há é de terceiros: `bootcrew/debian-bootc` (experimento, movido para `bootcrew/mono`, 75 estrelas, último push 19/03/2026), `DaemonCores/debian-bootc` (13 estrelas, push 15/12/2026) e `frostyard/debian-bootc-core` (17 estrelas, push 05/02/2026). Fonte: busca na API do GitHub em 21/12/2026.
- Consequência: a opção Debian da Estação depende de imagem própria sobre bootc não oficial. Isso é custo de manutenção que as outras duas bases não têm. Em termos de `produto/desenvolver-o-minimo`, é código próprio onde as outras bases têm integração pronta.
- O `estacao/imagens/debian` fixa `debian:13-slim` por digest, o que está correto como base de contêiner. O Debian em modo imutável não foi avaliado como suportado pelo projeto: **não confirmado**.
- Chromium no Debian 13: a versão em `trixie-security` é 156.0.8078.159, enquanto o Chromium estável do projeto upstream é 159.0.8154.112 (17/12/2026). Fonte: https://security-tracker.debian.org/tracker/source-package/chromium e https://chromiumdash.appspot.com/fetch_releases?channel=Stable&platform=Linux&num=1 (21/12/2026). O Debian segue uma série de correções atrasada em relação ao upstream. Se algum aviso do upstream se aplicar à 156, não confirmado aqui.

### Universal Blue (Bazzite, Aurora, Bluefin) como referência
- São imagens da comunidade sobre Fedora atomic, não bases para adotar. Mostram o que funciona na prática: Bazzite 45.20261221 em 21/12/2026 com KDE 6.8.4; Aurora (KDE, "estação de produtividade") com release estável em 17/12/2026; Bluefin em 18/12/2026. Licença Apache-2.0 nos três repositórios. Fonte: https://github.com/ublue-os/bazzite, https://github.com/ublue-os/aurora, https://github.com/ublue-os/bluefin.
- Uso recomendado: copiar práticas de CI (build em GitHub Actions, assinatura, `bootc` com camadas pequenas). Não herdar a imagem, porque o foco é jogo e uso pessoal, e a política de travas da Estação exige controle total do conteúdo.

### Flatcar Container Linux
- Projeto ativo (push 15/12/2026, Apache-2.0, https://github.com/flatcar/Flatcar). A versão estável atual não foi confirmada nesta rodada.
- Serve para servidores de contêiner, não para desktop. Pode ser candidato do domínio `servidores`, fora do escopo desta revisão.

### openSUSE Aeon / MicroOS
- O Aeon é o desktop imutável do openSUSE (GNOME), o Kalpa é o equivalente com Plasma. O estado atual de ambos **não foi confirmado**: o portal do Kalpa respondeu 403 e não foi achada página de versão estável. O openSUSE Leap 16.1 saiu em 03/11/2026 (https://endoflife.date/api/opensuse.json).
- Usa transactional-update e btrfs, não bootc. Fica fora da trilha (não há imagem em contêiner OCI para construir por CI no mesmo modelo).

## Decisão sugerida
1. **Corrigir já:** trocar o `fedora-bootc:43` por `44` ou `45` (ADR proposta, uma decisão). Isso não depende da escolha da base.
2. **Manter:** Alma 10 e Debian 13 como candidatas. A pergunta de aceitar a base continua com o laboratório.
3. **Peso da integração:** pela regra `desenvolver o mínimo`, as duas bases bootc oficiais (Fedora e Alma) têm vantagem sobre o Debian, que precisa de imagem não oficial. O peso real só vale se o parque tiver CPU abaixo de x86-64-v2.

## O que não foi confirmado
- CVEs específicos do bootc, ostree e rpm-ostree nesta rodada: não consultados.
- Estado do Aeon e do Kalpa, versão estável do Flatcar.
- Se o Alma 10 com Chromium de EPEL está atualizado: não verificado.
