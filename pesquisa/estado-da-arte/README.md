# Estado da arte das peças da Estação

Revisão de 21/12/2026 sobre o que o repositório adotou: versão estável atual, prazos de suporte, saúde do projeto, alternativas maduras e o que dá para integrar em vez de desenvolver (`produto/desenvolver-o-minimo`, `produto/custo-zero-de-licenca`). Cada afirmação traz a URL da fonte e a data de acesso. O que não foi achado está marcado como "não confirmado".

## Arquivos
| Arquivo | Assunto |
|---|---|
| [base-imutavel.md](base-imutavel.md) | Fedora bootc, AlmaLinux bootc, Debian, Universal Blue, Flatcar, openSUSE Aeon e MicroOS |
| [desktop-e-navegador.md](desktop-e-navegador.md) | KDE Plasma, COSMIC, Chromium com políticas, Firefox ESR, Flatpak e Distrobox |
| [instalador.md](instalador.md) | bootc install, Anaconda, Calamares, bootc-image-builder e osbuild |
| agente-de-estacao.md | Agente de estação. Escrito por outra frente e **ainda não presente** quando este índice foi feito |
| [atualizacoes-propostas.md](atualizacoes-propostas.md) | Versões fixadas que merecem troca, com o comando de verificação |

ADR nova, ainda *Proposta*: [Imagens Fedora bootc usam uma release suportada](../../docs/adr/estacao/fedora-bootc-release-suportada.md).

## Conclusão em linguagem simples

**O que está bem escolhido**
- Imagem imutável feita por CI (bootc). É o caminho com mais atividade hoje, e o repositório já constrói as três candidatas.
- AlmaLinux 10 como candidata: suporte até 2035 e imagem oficial.
- Debian 13 como candidata para máquina antiga: suporte até 2030, estendido até 2035.
- Plasma na Comum e Chromium com políticas, sem fork. As duas peças são ativas e dão pouca manutenção.
- Instalar com `bootc install` e gerar kickstart ou preseed a partir do manifesto, em vez de escrever um instalador novo.
- Calamares só como plano B.

**O que merece revisão**
- O prazo de atualização do Chromium. O pacote da base só é seguro se a imagem for reconstruída logo depois de um aviso crítico. No Debian 13 o Chromium está na série 156, e o upstream está na 159.
- O Plasma: a série 6.6 é LTS até 17/02/2029. Vale decidir se a Estação fixa a LTS.
- Debian como base imutável: não existe imagem bootc oficial, só de terceiros. Escolher o Debian significa manter imagem própria.
- Os digests fixos. O Dependabot não os atualiza sozinho, e eles congelam as correções de segurança da base.

**O que está desatualizado**
- `fedora-bootc:43`: o Fedora 43 saiu de suporte em 02/12/2026. Trocado por `fedora-bootc:45` em 22/12/2026 (ADR acima, Aceito (delegado)).
- O `ESTUDO.md` do instalador cita o bootc 1.17.1. A versão atual é a 1.17.7.
- Referências do `fedora:42` (fim de vida em 27/05/2026) no arquivo de digests.
- Notas de ferramenta: o `bootc-image-builder` agora tem fontes em `osbuild/image-builder`, e o Calamares migrou do GitHub para o Codeberg.

## Limites
- Nenhuma imagem foi reconstruída nem testada nesta rodada. Tudo vem de páginas e APIs públicas.
- CVEs específicos de bootc, ostree, Plasma, Flatpak e Anaconda não foram consultados. Só o Chromium foi comparado entre Debian e upstream.
- Aeon, Kalpa e a versão estável do Flatcar: não confirmados.
- Licença de cada componente: lida no repositório de origem quando indicada. Pacote por pacote, não verificado.
- O agente de estação não faz parte deste índice além da linha de referência.
