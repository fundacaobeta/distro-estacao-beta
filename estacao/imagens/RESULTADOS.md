# Resultados da rodada 1 (protótipo das três bases, edição Lite)

Dados brutos: `resultados/rodada-1.jsonl` (uma linha por base). Logs e tempos: `saida/` (não versionado).
Verificação da camada comum: `saida/verificacao-<base>.txt`.

## Tabela comparativa

Todas as medições são `linux/arm64`, em contêiner Docker Desktop no macOS, imagem `:base` e `:incr`.

| Item | Debian 13 | Fedora bootc 43 | AlmaLinux 10.3 bootc |
|---|---|---|---|
| É imagem bootc | não (rootfs OCI, `debian:13-slim`) | sim | sim |
| Ambiente gráfico na imagem | Xfce + LightDM | Xfce + LightDM | **Weston** (Wayland), sem Xfce |
| Tamanho (bytes no Docker) | 1.559.656.467 (1,56 GB) | 4.959.467.482 (4,96 GB) | 4.019.039.461 (4,02 GB) |
| Camadas | 5 | 69 | 69 |
| Pacotes (`dpkg`/`rpm`) | 402 | 820 | 705 |
| Tempo do build frio (s) | 200 | 1053 | 190 |
| Atualização incremental (+1 pacote) | tmux: 2 camadas, 4,7 MB | tmux: 2 camadas, 51,2 MB | htop: 2 camadas, 56,5 MB |
| Diferença de tamanho da imagem após o incremental | 4,4 MB | 67,6 MB | 75,2 MB |
| Tempo do incremental (s) | 8 na 1ª medição; 2860 na última (anômalo) | 76 na 1ª; 49 na última | 30 |
| Camada comum (15 itens) | 15 de 15 ok | 15 de 15 ok | 15 de 15 ok (desktop = Weston) |

Observações sobre os números:
- O pacote do incremental difere (tmux em Fedora e Debian, htop na Alma). A comparação entre bases é só de ordem de grandeza.
- O tempo do build frio depende de rede e cache. Fedora (1053 s) foi o primeiro build, com download das camadas base e do Xfce. Os três tempos não são comparáveis com rigor, e há só uma amostra por base.
- Debian incremental, 2860 s: a medição ficou muito acima das outras (a de 8 s antes e 2 s depois). O mais provável é parada do Docker Desktop durante o build (houve quedas na sessão). Trate como ruído, não como custo do Debian. Não foi repetida.
- Alma incremental, 30 s: vem de `saida/historico-tempos.txt` (1ª execução real). O `.tempo` da Alma guarda 0 s, de uma repetição com cache. A linha foi montada sem rebuild, a partir de `docker image inspect` e `docker history`.
- "Camadas novas" e "bytes" usam o diffid das camadas e o histórico. A diferença de tamanho da imagem (Alma 75,2 MB) é maior que a soma das camadas novas (56,5 MB). A causa não foi investigada (arredondamento do Docker e dados de metadados do rpm são hipóteses).
- Alma tem 705 pacotes e 4,0 GB mesmo sem Xfce. A base `almalinux-bootc` já traz kernel, initramfs e ferramentas bootc, o que também vale para o Fedora (tamanho dessa parte não medido).

## Verificação da camada comum

Comando por imagem: `docker run --rm --entrypoint sh -v .../verificar-camada-comum:/v.sh:ro beta-proto/<base>:base /v.sh`.

| Item | Debian | Fedora | Alma | O que o teste confere |
|---|---|---|---|---|
| noexec no `/home` | ok | ok | ok | existe `/usr/libexec/beta/noexec-home` executável |
| noexec no `/tmp` | ok | ok | ok | drop-in `tmp.mount.d` com `noexec` |
| polkit nega instalação | ok | ok | ok | existe `49-beta-sem-instalacao.rules` |
| fapolicyd instalado e permissivo | ok | ok | ok | binário presente, `permissive = 1` |
| usbguard instalado | ok | ok | ok | binário presente |
| flatpak de usuário desligado | ok | ok | ok | `flatpak` ausente e `beta-flatpak.sh` presente |
| Chromium | ok (156.0) | ok | ok (159.0) | `chromium` ou `chromium-browser` no PATH |
| pcscd e opensc | ok | ok | ok | binários presentes |
| Fontes Carlito, Caladea e Liberation | ok | ok | ok | `fc-list` |
| Desktop | Xfce | Xfce | Weston | `xfce4-session` ou `weston` |

Nenhum item falhou. Também conferi à parte que `fapolicyd.conf` tem `permissive = 1` nas três e que o `flatpak` não está instalado nas duas imagens rpm.

O que a verificação **não** prova, porque é estática (presença de arquivo e binário) e roda sem systemd:
- Os `noexec` de `/home` e `/tmp` só valem com a máquina inicializada. O contêiner não monta `tmp.mount` nem roda `beta-noexec-home.service`.
- A regra polkit é só um arquivo. Não houve teste de negação com um usuário comum real, nem do grupo `beta-ti`.
- O fapolicyd está em modo permissivo (só registra). Bloquear execução em `/home` e `/tmp` depende de regras e de teste em máquina.
- Flatpak "desligado" significa não instalado mais uma variável de ambiente. Se a TI instalar o Flatpak, vale a regra polkit.
- O build do Debian e das outras bases já roda o mesmo script como portão (último `RUN`), então um item ausente reprovaria o build.

## Limites e o que foi feito no Debian

- **arm64 em contêiner não é máquina real.** Nada aqui mede RAM, desempenho, boot, GPU ou o piso de 2 GB. Os tamanhos de x86-64 podem diferir um pouco. A Alma em x86-64-v2 (`--platform linux/amd64/v2`) não foi construída.
- **Não testa boot, kernel, atualização atômica (`bootc upgrade`, rollback) nem Secure Boot.** As imagens não viraram disco ou ISO.
- **Debian não é bootc.** Conferido no `debian/Containerfile`: parte de `debian:13-slim`, instala `systemd`, Xfce, LightDM, Chromium etc. e copia a camada comum. Não tem kernel, carregador nem init de boot, e não usa bootc. O arquivo diz que bootc em Debian é experimental em 2026 e está fora de escopo. A imagem serve para comparar tamanho e pacotes e como insumo para live-build ou mkosi. Por isso os "5 camadas" e a "atualização incremental" do Debian são de OCI, e não equivalem à atualização atômica do Fedora e da Alma.
- **Alma usa Weston no lugar de Xfce**, porque o AlmaLinux 10 e o EPEL 10 não trazem Xfce, LightDM nem servidor Xorg (só Xwayland). Isso reduz o tamanho e o número de pacotes da Alma e torna a comparação de edição desigual. Também afeta a spec `estacao/edicoes-e-ambiente-grafico`.
- Uma amostra por medida, sem repetição e sem controle de cache e rede.
- Cosign (assinatura) não foi exercitado.

## Leitura provisória para a regra de decisão da base (#53)

Não é decisão. Com os dados desta rodada:
- Fedora bootc e Alma bootc passam na mesma verificação e têm o modelo imutável preferido (ADR `estacao/imutavel-preferido`) já na imagem. Fedora é a maior e a mais lenta de construir. A Alma é 19% menor, mas só porque não tem Xfce.
- Debian é a menor (1,56 GB) e a de atualização mais leve, mas não é imutável nesta forma. Para atender a preferência pela imutabilidade ela exigiria trabalho a mais (bootc experimental, ou live-build/mkosi com outro mecanismo de atualização), o que pesa para uma equipe de 1 IA e 1 ou 2 pessoas.
- A Alma só entra em igualdade quando houver um ambiente gráfico adequado ao hardware modesto. Sem Xfce, a Lite precisa de decisão do dono sobre Weston ou outro ambiente, ou a Alma perde nesse critério.
- Tamanho e tempo de build, nesta amostra, pesam pouco frente a: ciclo de suporte, x86-64-v2, comportamento em máquina real e atualização atômica, que ainda não foram medidos.

## Ajustes sugeridos às specs
- `estacao/base-e-build`: registrar que o Debian da rodada 1 é rootfs OCI, e que a Alma ficou sem Xfce.
- `estacao/edicoes-e-ambiente-grafico`: decidir o ambiente da Lite na Alma.
- Acrescentar uma tarefa `[humano]` de medir em hardware real (boot, RAM em 2 GB, `bootc upgrade`/rollback, Secure Boot) e outra de repetir os builds com cache controlado.
