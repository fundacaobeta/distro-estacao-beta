# Escritório somente com ArtCraft

- **Domínio:** aplicativos
- **Data:** 2026-12-15
- **Status:** Aceito
- **Fontes:** issues #8, #52, #58, #60 (fundacaobeta/distro-estacao-beta)

## Contexto
O dono decidiu "sem LibreOffice e com ArtCraft" (#8). Depois, LibreOffice só como régua de laboratório (20b) e nenhum plano B fora do ArtCraft (21c) (#58). No corpus de prefeituras (#60), o WordCraft abriu 100% e perdeu 0,28% das palavras, o GridCraft divergiu em 7 de 16.893 fórmulas e a paginação igual à do Word ficou em 64 de 88. Seguem em aberto ICP-Brasil, PDF/A, Orca, pt-BR, VBA e senha.

## Decisão
A distro traz como escritório **somente** os Crafting Apps do ArtCraft: WordCraft, GridCraft, DeckCraft e PdfCraft (MIT ou Apache), em versões fixadas pelo catálogo. O LibreOffice não entra na distro nem em perfil. Ele é usado só como régua no laboratório. Não há suíte alternativa: as lacunas são tratadas por contribuição upstream e por regras operacionais, por exemplo assinatura no assinador gov.br enquanto o PdfCraft não suporta token.

## Status
Aceito.

## Consequências
- O risco de documento oficial que o ArtCraft não atende fica com a operação. Cada exceção é registrada.
- O pacote ocupa 1,09 GB. Isso pesa em disco pequeno e virou pergunta ao upstream.
- Os critérios de prontidão passam a ser a lista de prioridades de contribuição (`produto/contribuicao-upstream-artcraft`).
