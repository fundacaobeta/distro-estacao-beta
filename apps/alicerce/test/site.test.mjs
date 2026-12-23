// Testes do conteúdo gerado. Rodam sem rede e sem o Next: só o sync e a leitura de arquivos.
import { before, describe, it } from 'node:test';
import assert from 'node:assert/strict';
import { existsSync, readFileSync, readdirSync } from 'node:fs';
import { join, relative, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { sincroniza } from '../scripts/sync-content.mjs';

const APP = resolve(fileURLToPath(new URL('..', import.meta.url)));
const REPO = resolve(APP, '..', '..');
const CONTEUDO = join(APP, 'content', 'docs');
const PRODUTO = join(APP, 'content', 'produto');
const DOMINIOS = ['identidade', 'gestao', 'servidores', 'seguranca'];

const arquivos = (dir, ok) => {
  const out = [];
  for (const e of readdirSync(dir, { withFileTypes: true })) {
    const p = join(dir, e.name);
    if (e.isDirectory()) out.push(...arquivos(p, ok));
    else if (ok(p)) out.push(p);
  }
  return out;
};
const paginas = () => arquivos(CONTEUDO, (p) => /\.(md|mdx)$/.test(p));
const paginasProduto = () => arquivos(PRODUTO, (p) => /\.mdx$/.test(p));
const lerTudo = (lista) => lista.map((p) => [relative(APP, p), readFileSync(p, 'utf8')]);

let dados;
before(() => {
  dados = sincroniza();
});

describe('sync', () => {
  it('gera as páginas de início e de cada frente', () => {
    for (const rel of ['index.mdx', 'comecar/index.mdx', 'comecar/testar.mdx', 'conceitos/arquitetura.mdx', 'guias/index.mdx', 'guias/baixar.mdx', 'guias/contribuir.mdx', 'referencia/index.mdx', 'estudos/index.mdx', 'especificacoes/index.mdx', 'especificacoes/estado.mdx', 'especificacoes/decisoes/index.mdx', ...DOMINIOS.map((d) => `especificacoes/${d}/index.mdx`)]) {
      assert.ok(existsSync(join(CONTEUDO, rel)), `falta ${rel}`);
    }
  });

  it('gera spec, plano e tarefas para cada spec dos quatro domínios', () => {
    let esperadas = 0;
    for (const d of DOMINIOS) {
      for (const f of readdirSync(join(REPO, 'docs/specs', d), { withFileTypes: true }).filter((e) => e.isDirectory())) {
        esperadas += 1;
        for (const nome of ['index.md', 'plano.md', 'tarefas.md']) {
          assert.ok(existsSync(join(CONTEUDO, 'especificacoes', d, f.name, nome)), `falta ${d}/${f.name}/${nome}`);
        }
      }
    }
    assert.equal(dados.specs.length, esperadas);
    assert.ok(esperadas >= 16);
  });

  it('gera uma página para cada ADR dos quatro domínios, com status', () => {
    for (const d of DOMINIOS) {
      const fontes = readdirSync(join(REPO, 'docs/adr', d)).filter((a) => a.endsWith('.md') && a !== 'README.md');
      const geradas = dados.adrs.filter((a) => a.dominio === d);
      assert.equal(geradas.length, fontes.length, `ADRs de ${d}`);
      for (const a of geradas) {
        assert.ok(a.status && a.status !== 'Sem status', `ADR sem status: ${a.slug}`);
        assert.ok(existsSync(join(CONTEUDO, 'especificacoes', 'decisoes', d, `${a.slug}.md`)));
      }
    }
  });

  it('rotula toda ADR proposta como proposta no título', () => {
    const propostas = dados.adrs.filter((a) => a.classe === 'proposto');
    assert.ok(propostas.length >= 1, 'o teste espera ao menos uma proposta no repositório');
    for (const a of propostas) {
      const md = readFileSync(join(CONTEUDO, 'especificacoes', 'decisoes', a.dominio, `${a.slug}.md`), 'utf8');
      assert.match(md.split('\n')[1], /\(proposta\)/, a.slug);
    }
  });

  it('dá um nível de prova a toda spec e nenhuma está provada em máquina real', () => {
    for (const s of dados.specs) {
      assert.ok(['documento', 'conteiner', 'bloqueado'].includes(s.nivel), `${s.id}: nível ${s.nivel}`);
    }
    assert.equal(dados.roadmap.contagem['maquina-real'], 0);
    assert.ok(dados.roadmap.data, 'o ROADMAP precisa de data');
  });

  it('é determinístico: rodar duas vezes dá o mesmo resultado', () => {
    const antes = JSON.stringify(lerTudo(paginas()));
    sincroniza();
    assert.equal(JSON.stringify(lerTudo(paginas())), antes);
  });

  it('não deixa marcador de sincronização sem preencher', () => {
    for (const [rel, texto] of lerTudo([...paginas(), ...paginasProduto()])) {
      assert.doesNotMatch(texto, /SYNC:[A-Z_]+/, rel);
    }
  });
});

describe('links internos', () => {
  const rotas = () => {
    const r = new Set(['/', '/privacidade']);
    for (const p of paginas()) {
      const rel = relative(CONTEUDO, p).replace(/\.(md|mdx)$/, '').split('\\').join('/');
      r.add(rel === 'index' ? '/docs' : rel.endsWith('/index') ? `/docs/${rel.slice(0, -6)}` : `/docs/${rel}`);
    }
    for (const p of paginasProduto()) r.add(`/${relative(PRODUTO, p).replace(/\.mdx$/, '')}`);
    return r;
  };

  it('todo link interno das páginas aponta para uma página existente', () => {
    const existentes = rotas();
    const quebrados = [];
    for (const [rel, texto] of lerTudo([...paginas(), ...paginasProduto()])) {
      const alvos = [...texto.matchAll(/\]\((\/[^)\s#]*)(?:#[^)]*)?\)/g)].map((m) => m[1]).concat([...texto.matchAll(/href="(\/[^"#]*)/g)].map((m) => m[1]));
      for (const a of alvos) {
        const limpo = a.length > 1 ? a.replace(/\/$/, '') : a;
        if (!existentes.has(limpo)) quebrados.push(`${rel} -> ${a}`);
      }
    }
    assert.deepEqual(quebrados, []);
  });

  it('nenhum link relativo sobrou nas páginas copiadas do repositório', () => {
    const sobras = [];
    for (const [rel, texto] of lerTudo(paginas())) {
      const semCodigo = texto.replace(/```[\s\S]*?```/g, '').replace(/`[^`\n]*`/g, '');
      for (const m of semCodigo.matchAll(/\]\((?!https?:|\/|#|mailto:)([^)]+)\)/g)) sobras.push(`${rel} -> ${m[1]}`);
    }
    assert.deepEqual(sobras, []);
  });

  it('links do código do app (href literal) apontam para páginas existentes', () => {
    const existentes = rotas();
    const quebrados = [];
    const fontes = [...arquivos(join(APP, 'app'), (p) => /\.tsx?$/.test(p)), ...arquivos(join(APP, 'components'), (p) => /\.tsx?$/.test(p)), ...arquivos(join(APP, 'lib'), (p) => /\.tsx$/.test(p))];
    for (const f of fontes) {
      const t = readFileSync(f, 'utf8');
      for (const m of t.matchAll(/(?:href|url)[=:]\s*[{]?['"](\/[^'"#?]*)/g)) {
        const a = m[1].length > 1 ? m[1].replace(/\/$/, '') : m[1];
        if (a.startsWith('/img/') || existentes.has(a)) continue;
        quebrados.push(`${relative(APP, f)} -> ${m[1]}`);
      }
    }
    assert.deepEqual(quebrados, []);
  });
});

describe('texto do site', () => {
  const lista = () => lerTudo([...paginas(), ...paginasProduto()]);

  it('não tem caminho absoluto de máquina', () => {
    for (const [rel, texto] of lista()) {
      assert.doesNotMatch(texto, /\/Users\/|\/Volumes\/|\/private\/var\/|[A-Z]:\\Users\\|\/home\/(?!usuario|user|beta|ubuntu|debian)\w+\//, rel);
    }
  });

  it('não tem URL de rastreador nem de recurso de terceiros em tempo de execução', () => {
    const proibidos = /google-analytics|googletagmanager|doubleclick|facebook\.net|hotjar|plausible\.io|matomo|segment\.(io|com)|mixpanel|clarity\.ms|fonts\.googleapis|fonts\.gstatic|cdn\.jsdelivr|unpkg\.com|cdnjs/i;
    for (const [rel, texto] of lista()) {
      assert.doesNotMatch(texto.replace(/```[\s\S]*?```/g, ''), proibidos, rel);
    }
  });

  it('não afirma prova em máquina real', () => {
    const afirmacao = /(testad[oa]s?|provad[oa]s?|validad[oa]s?|homologad[oa]s?|medid[oa]s?|rodou|roda|rodando)\s+(em|numa?|no)\s+(máquina|hardware|equipamento)s?\s+(real|reais|físic[oa]s?)|prova em máquina real|validad[oa] em campo/i;
    const negacao = /\b(nenhum[a]?|não|nada|sem|0|ainda|hoje|nem|nunca|depende|exige|quando|se|até)\b/i;
    const suspeitas = [];
    for (const [rel, texto] of lista()) {
      for (const linha of texto.split('\n')) {
        if (afirmacao.test(linha) && !negacao.test(linha)) suspeitas.push(`${rel}: ${linha.slice(0, 160)}`);
      }
    }
    assert.deepEqual(suspeitas, []);
  });

  it('as páginas escritas à mão não prometem prazo, preço ou conformidade nem trazem status de trabalho', () => {
    const manual = [...lerTudo(arquivos(join(APP, 'conteudo-manual'), (p) => /\.mdx$/.test(p))), ...['app/page.tsx', 'components/FaixaEstagio.tsx', 'components/SiteFooter.tsx'].map((f) => [f, readFileSync(join(APP, f), 'utf8')])];
    const proibido = /R\$\s?\d|em preparação|em breve|será revisad|conferência pendente|versão de trabalho|garante conformidade|conforme a LGPD|economia de|economiza|Betim (é|como) (o )?cliente|em parceria com|apoio d[oa] (governo|ministério|prefeitura)/i;
    for (const [rel, texto] of manual) assert.doesNotMatch(texto, proibido, rel);
  });

  it('a página Baixar não publica link de imagem nem de pendrive', () => {
    const t = readFileSync(join(CONTEUDO, 'guias/baixar.mdx'), 'utf8');
    assert.doesNotMatch(t, /\.(iso|img|qcow2|raw\.xz)\b|releases\/download/i);
    assert.match(t, /minisign/);
  });
});

describe('estrutura de produto', () => {
  const menu = JSON.parse(readFileSync(join(APP, 'lib/menu.json'), 'utf8'));
  const produto = () => lerTudo(paginasProduto());

  it('o menu principal tem a Documentação apontando para /docs e não lista ADR nem spec', () => {
    assert.ok(menu.length >= 9);
    for (const m of menu) assert.doesNotMatch(`${m.texto} ${m.curto}`, /\b(ADRs?|specs?|decis[õo]es)\b/i, m.texto);
    const doc = menu.find((m) => m.texto === 'Documentação');
    assert.ok(doc, 'falta Documentação no menu');
    assert.equal(doc.url, '/docs');
    assert.ok(menu.every((m) => m.url === '/docs' || !m.url.startsWith('/docs')));
    const nomes = menu.map((m) => m.texto).join('|');
    for (const esperado of ['O produto', 'Como funciona', 'Testar', 'Estado e roteiro', 'Perguntas', 'Participar']) assert.match(nomes, new RegExp(esperado));
  });

  it('todo item do menu tem página, e /docs existe e está no cabeçalho e no rodapé', () => {
    for (const m of menu.filter((x) => x.url !== '/docs')) assert.ok(existsSync(join(PRODUTO, `${m.url.slice(1)}.mdx`)), m.url);
    assert.ok(existsSync(join(CONTEUDO, 'index.mdx')));
    assert.ok(existsSync(join(APP, 'app/docs/[[...slug]]/page.tsx')));
    assert.ok(!existsSync(join(APP, 'app/tecnico')));
    assert.match(readFileSync(join(APP, 'components/SiteFooter.tsx'), 'utf8'), /menu\.map/);
    assert.match(readFileSync(join(APP, 'lib/layout.shared.tsx'), 'utf8'), /menu\.map/);
    assert.match(readFileSync(join(PRODUTO, 'estado.mdx'), 'utf8'), /\(\/docs/);
  });

  // next.config.mjs importa o fumadocs-mdx: sem node_modules (CI) este teste é pulado.
  it('/tecnico redireciona para /docs, com os caminhos antigos mapeados', { skip: !existsSync(join(APP, 'node_modules', 'fumadocs-mdx')) && 'sem node_modules' }, async () => {
    const { REDIRECIONAMENTOS } = await import('../next.config.mjs');
    const mapa = new Map(REDIRECIONAMENTOS);
    assert.equal(mapa.get('/tecnico'), '/docs');
    assert.equal(mapa.get('/tecnico/estado'), '/docs/especificacoes/estado');
    for (const [, destino] of REDIRECIONAMENTOS) assert.match(destino, /^\/docs/);
  });

  it('o código do menu não lista specs nem ADRs', () => {
    const t = readFileSync(join(APP, 'lib/layout.shared.tsx'), 'utf8');
    assert.doesNotMatch(t, /\/tecnico|\/docs\/(especificacoes|decisoes)/);
  });

  it('todo id de Lastro (spec, decisão e estudo) existe nos dados', () => {
    const faltam = [];
    for (const [rel, t] of produto()) {
      for (const m of t.matchAll(/specs=\{\[([^\]]*)\]\}/g)) for (const id of [...m[1].matchAll(/'([^']+)'/g)].map((x) => x[1])) if (!dados.specs.some((x) => x.id === id)) faltam.push(`${rel}: spec ${id}`);
      for (const m of t.matchAll(/adrs=\{\[([^\]]*)\]\}/g)) for (const id of [...m[1].matchAll(/'([^']+)'/g)].map((x) => x[1])) if (!dados.adrs.some((x) => `${x.dominio}/${x.slug}` === id)) faltam.push(`${rel}: adr ${id}`);
      for (const m of t.matchAll(/estudos=\{\[([^\]]*)\]\}/g)) for (const id of [...m[1].matchAll(/'([^']+)'/g)].map((x) => x[1])) if (!dados.estudos.some((x) => x.fonte === id)) faltam.push(`${rel}: estudo ${id}`);
    }
    assert.deepEqual(faltam, []);
  });

  it('âncoras para páginas de produto apontam para um título existente', () => {
    const slug = (t) => t.toLowerCase().replace(/[^\p{L}\p{N}\s-]/gu, '').trim().replace(/\s+/g, '-');
    const ancoras = new Map();
    for (const [rel, t] of produto()) ancoras.set(`/${rel.split('/').pop().replace('.mdx', '')}`, new Set([...t.matchAll(/^#{2,3} (.+)$/gm)].map((m) => slug(m[1]))));
    const fontes = [...produto(), ...lerTudo([join(APP, 'app/page.tsx')])];
    const quebradas = [];
    for (const [rel, t] of fontes) {
      for (const m of t.matchAll(/(\/[a-z-]+)#([a-zà-ú0-9-]+)/g)) {
        if (ancoras.has(m[1]) && !ancoras.get(m[1]).has(m[2])) quebradas.push(`${rel}: ${m[0]}`);
      }
    }
    assert.deepEqual(quebradas, []);
  });

  it('versão e novidades: a versão vem do VERSION ou do padrão e aparece no estado e no rodapé', () => {
    const v = JSON.parse(readFileSync(join(APP, 'lib/versao.json'), 'utf8'));
    const raiz = existsSync(join(REPO, 'VERSION')) ? readFileSync(join(REPO, 'VERSION'), 'utf8').trim() : '0.1.0';
    assert.equal(v.versao, raiz);
    assert.equal(dados.versao, raiz);
    assert.match(readFileSync(join(PRODUTO, 'estado.mdx'), 'utf8'), new RegExp(`Versão ${raiz.replace(/\./g, '\\.')}`));
    assert.match(readFileSync(join(APP, 'components/SiteFooter.tsx'), 'utf8'), /VERSAO/);
    assert.equal(v.novidades, existsSync(join(REPO, `docs/RELEASE-${raiz}.md`)));
  });

  it('nenhuma página de produto oferece download nem caminho absoluto, e todas têm título e descrição', () => {
    for (const [rel, t] of produto()) {
      assert.doesNotMatch(t, /\.(iso|img|qcow2|raw\.xz)\b|releases\/download/i, rel);
      assert.doesNotMatch(t, /\/Users\/|\/Volumes\//, rel);
      assert.match(t, /^---\ntitle: ".+"\ndescription: ".+"\n---/, rel);
    }
  });

  it('a home mostra a faixa de estágio honesta e os dois chamados', () => {
    const home = readFileSync(join(APP, 'app/page.tsx'), 'utf8');
    const faixa = readFileSync(join(APP, 'components/FaixaEstagio.tsx'), 'utf8');
    assert.match(faixa, /testado em contêiner, ainda sem máquina real/);
    assert.match(home, /href="\/testar"/);
    assert.match(home, /href="\/participar"/);
  });
});

describe('imagens', () => {
  const fontes = () => [...arquivos(join(APP, 'app'), (p) => /\.tsx$/.test(p)), ...arquivos(join(APP, 'components'), (p) => /\.tsx$/.test(p))];

  it('o componente Imagem tem fallback da marca e usa a imagem só se ela existir', () => {
    const t = readFileSync(join(APP, 'components/Imagem.tsx'), 'utf8');
    assert.match(t, /temImagem\(`\$\{nome\}\.webp`\)/);
    assert.match(t, /data-fallback="imagem"/);
    assert.match(t, /role="img"/);
    assert.match(t, /aria-label=\{alt\}/);
  });

  it('nenhum <img> do código fica sem alt', () => {
    const sem = [];
    for (const f of fontes()) {
      for (const m of readFileSync(f, 'utf8').matchAll(/<img\b[^>]*>/gs)) if (!/\balt=/.test(m[0]) && !/\{\.\.\.props\}/.test(m[0])) sem.push(relative(APP, f));
    }
    assert.deepEqual(sem, []);
  });

  it('toda Imagem usada tem nome do brief, alt descritivo e dimensões', () => {
    const nomes = new Set(['hero-alicerce', 'identidade', 'gestao', 'servidores', 'workspace', 'deteccao', 'configuracao-como-codigo']);
    const usos = [];
    for (const [rel, t] of [...lerTudo(fontes()), ...lerTudo(arquivos(join(APP, 'conteudo-manual'), (p) => /\.mdx$/.test(p)))]) {
      if (rel.endsWith('Imagem.tsx')) continue;
      for (const m of t.matchAll(/\b(?:nome|imagem)[=:]\s*[{]?['"]([a-z-]+)['"]/g)) usos.push([rel, m[1]]);
    }
    assert.ok(usos.length >= 8);
    for (const [rel, n] of usos) assert.ok(nomes.has(n), `${rel}: imagem ${n} fora da lista`);
    assert.ok(usos.some(([, n]) => n === 'hero-alicerce'));
  });

  it('a meta Open Graph da imagem só entra se o arquivo existir', () => {
    const t = readFileSync(join(APP, 'lib/metadados.ts'), 'utf8');
    assert.match(t, /temImagem\(IMAGEM\)/);
    assert.match(t, /const IMAGEM = 'og-alicerce\.png'/);
  });

  it('o sync lista as imagens presentes e a home chama Testar e Documentação', () => {
    assert.ok(Array.isArray(JSON.parse(readFileSync(join(APP, 'lib/imagens.json'), 'utf8'))));
    const home = readFileSync(join(APP, 'app/page.tsx'), 'utf8');
    assert.match(home, /href="\/docs"/);
    assert.match(home, /href="\/testar"/);
  });
});
