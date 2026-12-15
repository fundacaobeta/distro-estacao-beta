# Nenhuma instalação pelo usuário sem aprovação da TI

- **Domínio:** estacao
- **Data:** 2026-12-15
- **Status:** Aceito
- **Fontes:** issues #7, #2, #52 (fundacaobeta/distro-estacao-beta)

## Contexto
O dono quer impedir shadow TI: "o servidor público não instala nada sem aprovação da TI, nem Flatpak, nem AppImage" (#7, #1).

## Decisão
O usuário comum não tem privilégio administrativo e não consegue instalar nem executar software fora do catálogo aprovado. Isso vale para pacotes, Flatpak, AppImage, binários em `/home` e `/tmp`, extensões e PWAs do navegador. A instalação vem só pelo catálogo da TI, entregue pelo BETA Control. As exceções são por perfil e ficam registradas.

## Status
Aceito.

## Consequências
- Exige controle de execução (`fapolicyd` ou equivalente), `noexec` em `/home` e `/tmp`, polkit fechado, bloqueio de Flatpak de usuário, USBGuard e política do navegador.
- Imutabilidade sozinha não basta: ela protege `/usr`, não `$HOME` (#2).
- O ArtCraft Launcher, que se autoatualiza, fica desligado. As versões vêm fixadas pelo catálogo.
- Cada trava precisa de teste de contorno no laboratório.
