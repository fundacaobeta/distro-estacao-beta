# Pendrive de teste: formato interno do manifesto `beta.pendrive/v2`

- **Domínio:** laboratorio
- **Data:** 2026-12-17
- **Status:** Proposto: formato interno do manifesto `v2` até a primeira construção em x86.
- **Fontes:** issues #53, #64 (fundacaobeta/distro-estacao-beta)

## Contexto
`laboratorio/pendrives-de-teste-bootaveis` (Aceito) decide o pendrive universal com boot direto, sem live. As imagens são geradas por CI e distribuídas com um manifesto assinado. O contrato do manifesto pertence à spec `laboratorio/pendrives-de-teste`. O esquema `beta.pendrive/v1`, do desenho anterior de 16/12/2026, está em `lab/pendrive/obsoleto/` e nunca foi publicado.

## Decisão
O manifesto de pendrive é o `beta.pendrive/v2`, assinado. O formato interno do `v2` é proposta e só se confirma na primeira construção em x86.

## Status
Proposto: formato interno do manifesto `v2` até a primeira construção em x86. O pendrive universal e o boot direto estão Aceitos em `laboratorio/pendrives-de-teste-bootaveis`.

## Consequências
- Até a primeira construção em x86, o formato interno do `v2` pode mudar.
