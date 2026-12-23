// Plugin remark: troca blocos ```mermaid por <Mermaid chart="..." />.
// O texto vai como atributo de string no AST (não é reanalisado como MDX), então `{`, `<` e `>`
// do diagrama não quebram o parse. Sem dependências: só percorre a árvore.
// Mesmo desenho do apps/alicerce, para uma futura extração para um pacote comum.

function visitar(no, pai, indice, fn) {
  fn(no, pai, indice);
  if (Array.isArray(no.children)) {
    for (let i = 0; i < no.children.length; i++) visitar(no.children[i], no, i, fn);
  }
}

export default function remarkMermaid() {
  return (arvore) => {
    visitar(arvore, null, 0, (no, pai, indice) => {
      if (!pai || no.type !== 'code' || String(no.lang || '').toLowerCase() !== 'mermaid') return;
      pai.children[indice] = {
        type: 'mdxJsxFlowElement',
        name: 'Mermaid',
        attributes: [{ type: 'mdxJsxAttribute', name: 'chart', value: String(no.value ?? '') }],
        children: []
      };
    });
  };
}
