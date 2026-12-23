// Testes dos diagramas Mermaid: plugin remark, sync e páginas geradas. Sem rede.
// Os que dependem de node_modules (compilador MDX) ou do build (.next) são pulados quando faltam, como no CI.
import { describe, it } from 'node:test';
import assert from 'node:assert/strict';
import { existsSync, readFileSync, readdirSync } from 'node:fs';
import { join, relative, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { remarkMermaid } from '../lib/remark-mermaid.mjs';
import { preparaMarkdown, sincroniza } from '../scripts/sync-content.mjs';

const APP = resolve(fileURLToPath(new URL('..', import.meta.url)));
const REPO = resolve(APP, '..', '..');
const TEM_MODULOS = existsSync(join(APP, 'node_modules', '@mdx-js', 'mdx'));
const SEM_MODULOS = !TEM_MODULOS && 'sem node_modules';
const FLOW = 'flowchart TD\n  A["Início {chave}"] --> B{Decide <b>?}\n  B -->|sim| C[Fim]';
const fixture = readFileSync(join(APP, 'test', 'fixtures', 'diagramas.mdx'), 'utf8');

const arquivos = (dir, ok) => {
  if (!existsSync(dir)) return [];
  const out = [];
  for (const e of readdirSync(dir, { withFileTypes: true })) {
    const p = join(dir, e.name);
    if (e.isDirectory()) out.push(...arquivos(p, ok));
    else if (ok(p)) out.push(p);
  }
  return out;
};
const blocos = (texto) => [...texto.matchAll(/^```mermaid\n([\s\S]*?)\n```/gm)].map((m) => m[1]);

describe('plugin remark-mermaid (árvore)', () => {
  const arvore = () => ({
    type: 'root',
    children: [
      { type: 'code', lang: 'mermaid', value: FLOW },
      { type: 'code', lang: 'js', value: 'const a = {};' },
      { type: 'code', lang: null, value: 'sem linguagem' },
      { type: 'blockquote', children: [{ type: 'code', lang: 'Mermaid', value: 'graph LR\nA-->B' }] }
    ]
  });

  it('converte o bloco mermaid em <Mermaid chart>, inclusive aninhado', () => {
    const t = arvore();
    remarkMermaid()(t);
    assert.equal(t.children[0].type, 'mdxJsxFlowElement');
    assert.equal(t.children[0].name, 'Mermaid');
    const [attr] = t.children[0].attributes;
    assert.equal(attr.name, 'chart');
    assert.equal(attr.value.value, JSON.stringify(FLOW));
    assert.equal(attr.value.data.estree.body[0].expression.value, FLOW);
    assert.equal(t.children[3].children[0].name, 'Mermaid');
  });

  it('deixa intactos os blocos de outras linguagens', () => {
    const t = arvore();
    remarkMermaid()(t);
    assert.deepEqual(t.children[1], { type: 'code', lang: 'js', value: 'const a = {};' });
    assert.deepEqual(t.children[2], { type: 'code', lang: null, value: 'sem linguagem' });
  });
});

describe('plugin remark-mermaid (compilador MDX)', { skip: SEM_MODULOS }, () => {
  const compila = async (fonte, format) => {
    const { compile } = await import('@mdx-js/mdx');
    return String(await compile(fonte, { format, remarkPlugins: [remarkMermaid], jsx: true }));
  };

  it('fixture MDX: flowchart e sequenceDiagram viram Mermaid com o texto intacto ({, < e >)', async () => {
    const js = await compila(fixture, 'mdx');
    assert.equal((js.match(/<Mermaid/g) ?? []).length, 2);
    for (const b of blocos(fixture)) assert.ok(js.includes(`chart={${JSON.stringify(b)}}`), 'texto do diagrama preservado como literal JSON');
    assert.ok(js.includes('flowchart TD') && js.includes('sequenceDiagram'));
    assert.ok(js.includes('language-js') && js.includes('const a = { b: 1 };'), 'bloco js segue como código');
  });

  it('fixture em Markdown puro (.md gerado pelo sync) também vira Mermaid', async () => {
    const md = fixture.replace(/^---[\s\S]*?---\n/, '');
    const js = await compila(md, 'md');
    assert.equal((js.match(/<Mermaid/g) ?? []).length, 2);
  });
});

describe('sync mantém os blocos mermaid', () => {
  const sintetico = ['Antes {x} <y>', '', '```mermaid', FLOW, '```', '', 'Depois [link](./inexistente.md)'].join('\n');

  it('preparaMarkdown não altera o conteúdo do bloco, em .md e em .mdx', () => {
    for (const mdx of [false, true]) {
      const saida = preparaMarkdown(sintetico, 'docs/specs/identidade/exemplo/spec.md', { mdx });
      assert.deepEqual(blocos(saida), [FLOW]);
    }
  });

  it('cada fonte do repositório com mermaid mantém todos os blocos na página gerada', () => {
    sincroniza();
    const geradas = arquivos(join(APP, 'content', 'docs'), (p) => /\.(md|mdx)$/.test(p)).map((p) => blocos(readFileSync(p, 'utf8'))).flat();
    const fontes = [
      ...arquivos(join(REPO, 'docs'), (p) => p.endsWith('.md')),
      ...arquivos(join(REPO, 'alicerce'), (p) => /(README|ESTUDO|RESULTADOS)\.md$/.test(p))
    ].map((p) => blocos(readFileSync(p, 'utf8'))).flat();
    // Toda página gerada com diagrama tem o texto igual ao de alguma fonte.
    for (const g of geradas) assert.ok(fontes.includes(g), 'diagrama gerado sem fonte igual');
  });
});

describe('páginas geradas após o build', () => {
  const html = join(APP, '.next', 'server', 'app');
  const SEM_BUILD = !existsSync(html) && 'sem build (.next)';

  it('páginas de /docs com mermaid têm o componente no HTML', { skip: SEM_BUILD }, () => {
    const dir = join(APP, 'content', 'docs');
    for (const p of arquivos(dir, (f) => /\.(md|mdx)$/.test(f))) {
      const n = blocos(readFileSync(p, 'utf8')).length;
      if (!n) continue;
      const rel = relative(dir, p).replace(/\.(md|mdx)$/, '').replace(/(^|\/)index$/, '');
      const arq = join(html, 'docs', rel || 'index') + '.html';
      assert.ok(existsSync(arq), `sem HTML de ${rel}`);
      assert.equal((readFileSync(arq, 'utf8').match(/data-mermaid="/g) ?? []).length, n, `diagramas em ${rel}`);
    }
  });

  it('/como-funciona tem o diagrama de arquitetura', { skip: SEM_BUILD }, () => {
    const arq = join(html, 'como-funciona.html');
    assert.ok(existsSync(arq));
    const h = readFileSync(arq, 'utf8');
    assert.ok(h.includes('data-mermaid="'));
    assert.ok(h.includes('flowchart LR'), 'código-fonte no <noscript> como alternativa');
  });
});
