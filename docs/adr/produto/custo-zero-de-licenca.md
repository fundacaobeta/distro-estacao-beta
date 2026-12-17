# Custo zero de licença, com custos obrigatórios de plataforma aceitos

- **Domínio:** produto
- **Data:** 2026-12-15
- **Status:** Aceito
- **Fontes:** issues #48, #54, #17, #57 (fundacaobeta/distro-estacao-beta)

## Contexto
Vários componentes avaliados têm edição paga: Fleet Premium, Ubuntu Pro (parte do ADSys), pasta `/proprietary` do Dokploy, Stalwart Enterprise, Headwind pago e RustDesk Pro (#48, #54). Para 7 mil máquinas o Fleet Premium custaria cerca de US$ 588 mil por ano. O dono decidiu "não vamos pagar nada" e depois aceitou "os custos obrigatórios, como o da Apple".

## Decisão
Nenhum componente pode exigir licença, assinatura ou edição paga quando existe caminho livre. Se uma função só existir na edição paga, ela é montada com outros componentes livres ou fica fora. **Taxas obrigatórias de plataforma**, sem as quais a função não existe, são aceitas e registradas com valor, periodicidade, pagador e função liberada. Exemplos: Apple Developer Program para MDM Apple, registros Android, domínios.

## Status
Aceito.

## Consequências
- Fleet Premium, Ubuntu Pro, Dokploy proprietário, Stalwart Enterprise, Headwind pago, RustDesk Pro, CrossOver e Tactical RMM ficam fora.
- Funções pagas nesses produtos (multi-tenant, papéis, auditoria, bloqueio remoto) são cobertas por componentes livres ou por uma instância por prefeitura.
- Licenças Microsoft das máquinas Windows em convivência são da prefeitura, que já as tem (`aplicativos/compatibilidade-windows-wine`). A Beta não usa Windows remoto nem VM Windows.
- Toda issue de componente novo precisa declarar que a função usada está na edição livre.
