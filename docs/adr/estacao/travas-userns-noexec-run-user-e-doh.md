# Travas da #7: namespaces de usuário, noexec em /run/user e lista ampla de DoH

- **Domínio:** estacao
- **Data:** 2026-12-17
- **Status:** Aceito (delegado)
- **Fontes:** issue #7 (fundacaobeta/distro-estacao-beta); decisão D25 delegada

## Contexto
A bateria de contornos de `estacao/travas-shadow-ti` mostrou três lacunas: criar namespaces de usuário com `unshare` permite montar e executar fora das travas; `/run/user` aceita execução; e a lista de servidores DoH muda com frequência.

## Decisão
Três travas, aprovadas: (1) **bloquear `unshare` de namespaces de usuário** para usuário comum; (2) montar **`/run/user` com `noexec`**; (3) um **timer que atualiza a lista ampla de DoH** conhecidos no firewall.

## Status
Aceito (delegado). Decisão tomada em 17/12/2026 pelo coordenador, por delegação do dono ("você pode trabalhar mais sem mim, pense nas melhores decisões, teste e valide e me pergunte somente o necessário"). O dono pode revê-la a qualquer momento.

## Consequências
- O Chromium usa namespaces de usuário no sandbox. A trava (1) precisa de exceção para o sandbox do navegador (por exemplo, perfil AppArmor), e a bateria da spec precisa provar que o Chromium continua abrindo e que o `unshare` do usuário falha.
- Com `noexec` em `/run/user`, verificar o efeito em sessão gráfica, Flatpak de sistema e Wine, como o CA3 já pede para `/home`.
- A lista de DoH é atualizada por timer com fonte e hash registrados, e falha de atualização mantém a lista anterior.
- As políticas em `estacao/politicas/` seguem a spec e são implementadas em outra frente.
