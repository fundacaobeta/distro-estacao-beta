# Fontes métricas livres e substitutas do Zorin

- **Domínio:** estacao
- **Data:** 2026-12-15
- **Status:** Aceito
- **Fontes:** issues #38, #60, #21 (fundacaobeta/distro-estacao-beta)

## Contexto
Nos 99 DOCX de prefeituras, as fontes mais usadas são Arial, Times New Roman, Calibri, Tahoma, Segoe UI, Courier New, Verdana e Cambria. Instalar Carlito, Caladea e um clone de Tahoma levou a paginação igual à da régua de 52% para 67%. A paginação igual à do Word ficou em 64 de 88 (#60). O dono aprovou incluir também as substitutas do Zorin (pergunta 22).

## Decisão
A imagem traz as fontes métricas livres do Debian (Carlito, Caladea, Liberation, Croscore) e as substitutas do Zorin para fontes sem equivalente: Taquoma, Springald, Hindoe UI, Fauxdana, Intos, Outfit Gothic e Smack Dab. Cada uma só entra **depois da conferência da licença**, com regra do fontconfig ligando o nome Microsoft à substituta. As fontes Microsoft não entram na imagem.

## Status
Aceito.

## Consequências
- Melhora a compatibilidade do ArtCraft sem código novo.
- Requer inventário de licenças das fontes e aviso de copyright no pacote.
