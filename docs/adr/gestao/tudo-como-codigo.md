# Toda a configuração como código

- **Domínio:** gestao
- **Data:** 2026-12-15
- **Status:** Aceito
- **Fontes:** issues #43, #44, #45, #46 (fundacaobeta/distro-estacao-beta)

## Contexto
O dono pediu que a configuração de tudo viesse como código (#43). A equipe mínima exige automação e reprodutibilidade.

## Decisão
Imagem, perfis, políticas da estação, navegador, identidade, infraestrutura, aplicativos e regras de segurança são definidos como código, em camadas de herança: núcleo Beta, esfera ou estado, consórcio, órgão, secretaria e máquina. Cada prefeitura tem um repositório de tenant validado por esquema. As máquinas puxam um **pacote assinado** gerado do Git, sem clonar o repositório. O núcleo fixa travas que as camadas de baixo só podem reforçar.

## Status
Aceito.

## Consequências
- O contrato do repositório do tenant é definido em `gestao/configuracao-como-codigo`.
- Órgão sem TI usa um painel que gera pull request, sem editar YAML.
- Segredos com SOPS e age ou com OpenBao. Nunca em texto no repositório.
