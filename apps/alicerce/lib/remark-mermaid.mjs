// Plugin remark próprio, sem dependência: troca blocos ```mermaid por <Mermaid chart="..." />.
// O texto do diagrama vai como literal JSON no atributo (não é reanalisado como MDX), então "{", "<" e ">" não quebram o parse.
// Funciona em .md e em .mdx: o nó leva também data.hName/hProperties, que o caminho Markdown puro usa.

// chart={"...JSON..."}: o texto vai como literal de string, sem passar pelo parse de MDX.
function expressao(texto) {
  const raw = JSON.stringify(texto);
  return {
    type: 'mdxJsxAttributeValueExpression',
    value: raw,
    data: { estree: { type: 'Program', sourceType: 'module', body: [{ type: 'ExpressionStatement', expression: { type: 'Literal', value: texto, raw } }] } }
  };
}

function troca(no) {
  if (!Array.isArray(no.children)) return;
  no.children = no.children.map((filho) => {
    if (filho.type === 'code' && typeof filho.lang === 'string' && filho.lang.toLowerCase() === 'mermaid') {
      return {
        type: 'mdxJsxFlowElement',
        name: 'Mermaid',
        attributes: [{ type: 'mdxJsxAttribute', name: 'chart', value: expressao(filho.value) }],
        children: [],
        data: { hName: 'Mermaid', hProperties: { chart: filho.value } }
      };
    }
    troca(filho);
    return filho;
  });
}

export function remarkMermaid() {
  return (arvore) => troca(arvore);
}

export default remarkMermaid;
