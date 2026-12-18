# Quarta edição client: a Workstation existe

- **Domínio:** estacao
- **Data:** 2026-12-17
- **Status:** Aceito
- **Fontes:** issue #21 (fundacaobeta/distro-estacao-beta), decisão do dono de 17/12/2026

## Contexto
A ADR `estacao/edicoes-lite-comum-escolar` fixou três edições client (Lite, Comum e Escolar). Quatro perfis do catálogo (`engenharia-cad`, `geoprocessamento`, `audiovisual` e `desenvolvimento`) pedem 16 GB de RAM e GPU, e a Comum não os atende.

## Decisão
Existe uma **quarta edição client, a Workstation**, ao lado de Lite, Comum e Escolar. A edição é decisão do dono, tomada em 17/12/2026 na #21. O desenho técnico (imagem própria, piso de 16 GB e GPU, camada de pacotes) está em `estacao/edicao-workstation` e segue Proposto até a medição em máquina real.

## Status
Aceito (decisão do dono).

## Consequências
- Os textos que dizem "três edições" ou excluem uma "quarta edição" passam a falar em quatro edições client, ou em "Lite, Comum e Escolar" quando o assunto é só esse trio.
- A `estacao/edicoes-lite-comum-escolar` continua valendo para as três edições que define e ganha uma nota de referência a esta ADR.
- Se a medição reprovar o desenho técnico, a edição continua existindo, e o desenho muda por nova versão de `estacao/edicao-workstation`.
