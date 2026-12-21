# Estado da arte: desktop, navegador e distribuição de aplicativos

Acesso às fontes em 21/12/2026. Escopo: o desktop da Comum e da Workstation (Plasma), o navegador padrão (Chromium com políticas gerenciadas) e as camadas Flatpak e Distrobox. Relacionado: `estacao/edicoes-lite-comum-escolar`, `estacao/chromium-navegador-padrao`, `estacao/navegador-personalizado-sem-fork`, `estacao/nenhuma-instalacao-sem-ti`.

## Resultado em poucas linhas
- **Bem escolhido:** Plasma na Comum e Chromium com políticas gerenciadas sem fork. Os dois são mantidos ativamente e dão menos manutenção do que as alternativas.
- **Merece revisão:** o Plasma 6.6 é LTS (suporte até 17/02/2029). Para um parque de 7 mil máquinas, fixar a série LTS é mais estável do que acompanhar o 6.8. A base escolhida define qual versão chega: o Fedora entrega a série recente, e a série no EPEL 10 do Alma não foi confirmada.
- **Merece revisão:** o Chromium do Debian 13 está 3 séries atrás do upstream (156 contra 159). Para um navegador exposto à internet, isso pesa na escolha da base.
- **Sem desatualização clara** em desktop e navegador que justifique ADR nova.

## KDE Plasma
| Série | Versão | Lançamento | Fim | Fonte |
|---|---|---|---|---|
| 6.8 | 6.8.4 (01/12/2026) | 14/10/2026 | em suporte | https://endoflife.date/api/kde-plasma.json |
| 6.7 | 6.7.6 (03/11/2026) | 16/06/2026 | 14/10/2026 (encerrada) | idem |
| **6.6 (LTS)** | 6.6.7 (16/10/2026) | 17/02/2026 | **17/02/2029** | idem |

- O Plasma é desenvolvido pela comunidade KDE, com ciclo de cerca de 4 meses e agora uma série LTS. Isso reduz o custo de acompanhar versões numa equipe mínima.
- A medição do repositório (Plasma 462 MiB e Xfce 160 MiB, `estacao/edicoes-lite-comum-escolar`) continua a razão de usar Xfce ou LXQt na Lite. Nada novo achado que mude isso.
- O Alma 10 não tem Xorg. O repositório já trata isso (sessão Wayland com Xwayland em `estacao/imagens/alma-atomic/Containerfile.comum`). Vale testar impressão, token e remoto em Wayland no laboratório.
- Pacotes: no Alma, Plasma e Chromium vêm do EPEL 10 (comentários do próprio Containerfile). O EPEL é mantido pelo Fedora, sem garantia de suporte de longo prazo igual ao do RHEL. **Versão do Plasma no EPEL 10: não confirmado.**

## COSMIC
- COSMIC Epoch 1.12.0, publicado em 01/12/2026 (https://github.com/pop-os/cosmic-epoch/releases/tag/epoch-1.12.0). Escrito em Rust, mantido pela System76, ativo.
- A versão 1.x existe e evolui rápido, com correções de quedas e do protocolo de captura de tela ainda na lista de mudanças. Para uso em órgão público, falta maturidade comprovada em impressão, acessibilidade e gerenciamento central de configuração. Isso é avaliação sobre as notas de versão, **não medida em laboratório**.
- Recomendação: acompanhar, não adotar. Reavaliar quando houver política gerenciada equivalente à do Plasma (KConfig imutável, `kdeglobals`, travas de painel).

## Chromium com políticas gerenciadas
- Versão estável upstream: 159.0.8154.112, de 17/12/2026 (https://chromiumdash.appspot.com/fetch_releases?channel=Stable&platform=Linux&num=1).
- Debian: trixie-security tem 156.0.8078.159; sid tem 156.0.8078.159 (https://security-tracker.debian.org/tracker/source-package/chromium, 21/12/2026). Fedora e EPEL: versão **não confirmada**.
- As políticas gerenciadas (`/etc/chromium/policies/managed`) são o mecanismo oficial do Chromium para empresas e são adequadas ao ADR `estacao/navegador-personalizado-sem-fork`. A integração é mínima: o conjunto de políticas é código declarativo do repositório (`estacao/politicas/chromium`).
- Risco real: o Chromium recebe correções de segurança críticas várias vezes por mês. O modelo "pacote da base" só é seguro se a imagem for reconstruída e distribuída com frequência. Os digests fixos nos `Containerfile` (`.github/DIGESTS-PROPOSTOS.md`) congelam a base até alguém trocá-los, e isso inclui o navegador. O fluxo de atualização precisa de prazo (por exemplo, até 7 dias depois de um aviso crítico). **Esse prazo não está definido no repositório: sugerido como tarefa.**
- Alternativa madura: Firefox ESR, versão 153.9.0esr (https://product-details.mozilla.org/1.0/firefox_versions.json, 21/12/2026). Tem política em `policies.json` e ciclo de ESR previsível. O repositório já mediu (`estacao/chromium-navegador-padrao`): 665 MiB do Chromium contra 1.155 MiB do Firefox em 3 sites de governo. A escolha por Chromium se sustenta pela medição. O Firefox continua como plano de saída se o Chromium do Debian atrasar demais ou houver mudança de licença.
- Navegadores derivados de Chromium com ajuste de privacidade foram tratados no ADR de "sem fork". Sem novidade que reabra a decisão.

## Flatpak
- Flatpak 1.18.6 estável (24/11/2026) e série 1.19 em desenvolvimento (1.19.4, pré-lançamento). Licença LGPL-2.1, projeto ativo (push 18/12/2026). Fonte: https://github.com/flatpak/flatpak/releases.
- A Estação bloqueia Flatpak de usuário (`estacao/nenhuma-instalacao-sem-ti`). Faz sentido usar só Flatpak de sistema, com remoto controlado pela TI, como forma de entregar aplicativos de catálogo aprovado sem reconstruir a imagem. Isso integra um existente em vez de desenvolver.

## Distrobox
- Distrobox 1.8.2.6 estável e 2.0.0-rc.5 em pré-lançamento (23/11/2026). GPL-3.0, push 15/12/2026. Fonte: https://github.com/89luca89/distrobox/releases.
- Contraditório com a regra "nenhuma instalação sem a TI": o Distrobox cria ambientes onde o usuário instala pacotes com `sudo` dentro do contêiner. Só cabe na Workstation de desenvolvimento, sob as exceções já previstas (`estacao/workstation-excecoes-as-travas`). Em Lite, Comum e Escolar deve ficar fora do catálogo. A 2.0 ainda é RC e não deve entrar numa imagem de produção.

## Pendente de confirmação
- Versão do Plasma e do Chromium nas imagens que o repositório realmente constrói: depende do `make` das imagens. Comando em `atualizacoes-propostas.md`.
- CVEs específicos do Plasma e do Flatpak nesta rodada: não consultados.
