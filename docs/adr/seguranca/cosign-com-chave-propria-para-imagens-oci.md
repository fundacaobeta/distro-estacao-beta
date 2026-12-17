# Imagens OCI assinadas com cosign e chave própria, sem keyless

- **Domínio:** seguranca
- **Data:** 2026-12-17
- **Status:** Aceito (delegado)
- **Fontes:** issues #39, #45 (fundacaobeta/distro-estacao-beta); decisão D31 delegada

## Contexto
`gestao/assinatura-minisign-e-segredos-age` rejeita o cosign keyless, porque ele grava metadados no Rekor público e depende do Fulcio. Mesmo assim, a spec `seguranca/cadeia-de-software-segura` mandava testar "cosign keyless", e imagens OCI são verificadas por ferramentas de contêiner que entendem cosign.

## Decisão
As **imagens OCI são assinadas com cosign usando chave própria** (sem keyless e **sem Rekor público**). Os **pacotes, o ponteiro do canal e os manifestos continuam com minisign**.

## Status
Aceito (delegado). Decisão tomada em 17/12/2026 pelo coordenador, por delegação do dono ("você pode trabalhar mais sem mim, pense nas melhores decisões, teste e valide e me pergunte somente o necessário"). O dono pode revê-la a qualquer momento.

## Consequências
- Cada ferramenta tem um papel: minisign para pacote do tenant, ponteiro de canal e manifesto; cosign com chave local para imagem OCI.
- A chave do cosign entra na cerimônia de chaves e é guardada com SOPS e age. A verificação offline usa a chave pública, sem log de transparência.
- A tarefa T3 de `seguranca/cadeia-de-software-segura` troca o teste keyless por teste com chave própria.
- Sem log público, a detecção de assinatura indevida depende do registro interno da Beta.
