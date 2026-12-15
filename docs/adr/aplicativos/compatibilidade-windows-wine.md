# Compatibilidade com Windows: Wine ao máximo, ReactOS em alfa e convivência com Windows

- **Domínio:** aplicativos
- **Data:** 2026-12-15
- **Status:** Aceito
- **Fontes:** issues #25, #37 (fundacaobeta/distro-estacao-beta)

## Contexto
As prefeituras têm sistemas que só rodam no Windows. O dono quer "sempre ter o Wine" e acha o ReactOS interessante (#37). O ReactOS 0.4.16 ainda é alfa. VM ou Windows remoto exigem licenças Microsoft. O dono decidiu (perguntas 3 e 18): ReactOS em alfa, abrindo issues para ajudar o projeto. Mesmo com licenças Windows nas prefeituras, ele não quer Windows remoto: "penso em Wine mesmo e evitar o máximo usar Windows; vamos coexistir; vão ter máquinas que não vamos migrar".

## Decisão
O **Wine** é o caminho para aplicativos Windows, com pipeline próprio de versão e base de compatibilidade por aplicativo. **Windows remoto e VM Windows não são usados**, mesmo quando a prefeitura tem licença. O **ReactOS** fica em laboratório (alfa), e a Beta contribui com o projeto por issues e testes. Haverá **convivência**: máquinas que não forem migradas continuam em Windows e são gerenciadas pelo BETA Control.

## Status
Aceito.

## Consequências
- Aplicativo que não roda no Wine deixa a máquina em Windows. Isso é registrado por aplicativo e por máquina.
- O BETA Control precisa gerenciar Windows desde a primeira versão (`gestao/beta-control-uem-multiplataforma`).
- CrossOver fica fora (custo zero).
- Contribuir com o ReactOS também ajuda o Wine, porque os dois compartilham DLLs.
