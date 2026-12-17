# instalar-debian: Estação Beta sobre um Debian 13 instalado

Leva um Debian 13 recém-instalado (Xfce) ao estado de políticas da Estação Beta, sem imagem própria. Serve para a bancada x86 (Acer A515-54 do Danilo). Passo a passo para quem instala: [`GUIA-DANILO-8GB.md`](../GUIA-DANILO-8GB.md), seção 5.

| Arquivo | O que faz |
|---|---|
| `aplicar-beta.sh` | Aplica, verifica, endurece o fapolicyd ou desfaz. Roda como root, dentro do repositório. |
| `verificar-instalado.sh` | Verificador instalado em `/usr/libexec/beta/verificar-instalado`. |
| `testar.sh` | Teste estático, sem rede, sem Docker, sem root. |
| `vm/estado.sh` | Foto do estado do Debian (antes e depois), para provar o `--desfazer`. |
| `vm/provas.sh` | Provas dentro da VM depois da aplicação (pacotes, políticas, noexec, userns, Chromium). |
| `ESTUDO.md` | Prova em VM x86-64 emulada, medições, achados e o que não foi verificado. |

## Uso

```sh
sudo bash lab/bancada-x86/instalar-debian/aplicar-beta.sh --edicao lite     # lite | comum | escolar
sudo bash lab/bancada-x86/instalar-debian/aplicar-beta.sh --so-verificar
sudo bash lab/bancada-x86/instalar-debian/aplicar-beta.sh --endurecer-fapolicyd
sudo bash lab/bancada-x86/instalar-debian/aplicar-beta.sh --desfazer
```

- Não toca em disco, partição nem boot (o `testar.sh` confere que nenhuma ferramenta de disco aparece no script).
- Pede `sim` antes de: instalar e gravar as políticas, criar o usuário da TI, ligar o USBGuard, tirar o sudo de alguém, endurecer o fapolicyd e desfazer.
- Na primeira rodada o fapolicyd fica permissivo (`permissive = 1`). O sudo fica só com o grupo `beta-ti`; o primeiro usuário só perde o sudo com `--remover-sudo`.
- O USBGuard se desliga sozinho em 10 minutos (`--minutos-usbguard`) se ninguém confirmar que teclado e mouse respondem.
- Tudo que muda fica em `/var/lib/beta-instalacao/` (`registro.log`, `criados.lst`, `backup/`, `pacotes.lst`, `unidades.lst`, `usuarios.lst`).
- `--assumir-sim` e `--senha-ti-stdin` existem só para teste em VM descartável.

## Teste

```sh
sh lab/bancada-x86/instalar-debian/testar.sh
sh lab/bancada-x86/testar.sh
```

A prova em VM não roda aqui: ver `ESTUDO.md`.
