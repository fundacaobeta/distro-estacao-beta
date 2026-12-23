// Landmarks e metadados por página. Sem rede. Os testes sobre o HTML dependem do build (.next) e são pulados sem ele, como no CI.
import { describe, it } from 'node:test';
import assert from 'node:assert/strict';
import { existsSync, readFileSync, readdirSync } from 'node:fs';
import { dirname, join, relative, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const APP = resolve(dirname(fileURLToPath(import.meta.url)), '..');
const OG_IMAGEM = 'og-estacao.png';
const HTML = join(APP, '.next', 'server', 'app');
const SEM_BUILD = !existsSync(HTML) && 'sem build (.next)';
const IGNORADAS = new Set(['_not-found', '_global-error', '404', '500']);

const arquivos = (dir, ok) =>
  readdirSync(dir, { withFileTypes: true }).flatMap((e) => {
    const p = join(dir, e.name);
    if (e.isDirectory()) return arquivos(p, ok);
    return ok(p) ? [p] : [];
  });
const rotasHtml = () => arquivos(HTML, (p) => p.endsWith('.html')).filter((p) => !IGNORADAS.has(relative(HTML, p).replace(/\.html$/, '')));
const meta = (h, chave) => [...h.matchAll(new RegExp(`<meta (?:property|name)="${chave}" content="([^"]*)"`, 'g'))].map((m) => m[1]);

describe('um único main por página (código)', () => {
  it('nenhuma página nem componente do site declara <main> (o main é do layout do Fumadocs)', () => {
    for (const dir of ['app', 'components']) {
      for (const p of arquivos(join(APP, dir), (f) => f.endsWith('.tsx'))) {
        assert.ok(!/<main[\s>]/.test(readFileSync(p, 'utf8')), `<main> em ${relative(APP, p)}`);
      }
    }
  });

  it('o alvo do "pular para o conteúdo" existe em cada tipo de página', () => {
    assert.match(readFileSync(join(APP, 'app', 'layout.tsx'), 'utf8'), /href="#conteudo"/);
    for (const rel of ['app/(site)/page.tsx', 'app/(site)/[pagina]/page.tsx', 'app/(site)/privacidade/page.tsx', 'app/docs/[[...slug]]/page.tsx']) {
      assert.match(readFileSync(join(APP, rel), 'utf8'), /id="conteudo"/, rel);
    }
  });
});

describe('URL base (código)', () => {
  const ambiente = join(APP, 'lib', 'ambiente.ts');
  let n = 0;
  const base = async (valor) => {
    const antes = process.env.NEXT_PUBLIC_SITE_URL;
    if (valor === undefined) delete process.env.NEXT_PUBLIC_SITE_URL;
    else process.env.NEXT_PUBLIC_SITE_URL = valor;
    try {
      return (await import(`${ambiente}?v=${n++}`)).URL_BASE;
    } finally {
      if (antes === undefined) delete process.env.NEXT_PUBLIC_SITE_URL;
      else process.env.NEXT_PUBLIC_SITE_URL = antes;
    }
  };

  it('aceita só URL http(s) real e descarta .invalid, localhost, texto solto e protocolos estranhos', async () => {
    assert.equal(await base('https://estacao.exemplo.org/'), 'https://estacao.exemplo.org');
    for (const ruim of [undefined, '', 'exemplo', 'https://estacao.exemplo.invalid', 'http://localhost:3000', 'ftp://exemplo.org', 'javascript:alert(1)']) {
      assert.equal(await base(ruim), undefined, String(ruim));
    }
  });

  it('o ajudante de metadados não escreve .invalid e só emite og:url e og:image com URL_BASE', () => {
    const t = readFileSync(join(APP, 'lib', 'metadados.ts'), 'utf8');
    assert.ok(!/invalid/i.test(t));
    assert.match(t, /URL_BASE \? \{ url: p\.caminho \}/);
    assert.match(t, /URL_BASE && temImagem\(IMAGEM\)/);
    assert.match(readFileSync(join(APP, 'app', 'layout.tsx'), 'utf8'), /URL_BASE \? \{ metadataBase: new URL\(URL_BASE\) \}/);
  });

  it('toda página de produto, de docs e de privacidade usa o ajudante de metadados', () => {
    for (const rel of ['app/(site)/[pagina]/page.tsx', 'app/(site)/privacidade/page.tsx', 'app/docs/[[...slug]]/page.tsx']) {
      assert.match(readFileSync(join(APP, rel), 'utf8'), /metadadosDaPagina\(/, rel);
    }
  });
});

describe('HTML gerado pelo build', { skip: SEM_BUILD }, () => {
  it('há páginas de produto e de docs para conferir', () => {
    const rotas = rotasHtml().map((p) => relative(HTML, p));
    assert.ok(rotas.length >= 50, `só ${rotas.length} páginas`);
    assert.ok(rotas.some((r) => r.startsWith('docs/')));
  });

  it('cada página tem exatamente um <main>', () => {
    for (const p of rotasHtml()) {
      const n = (readFileSync(p, 'utf8').match(/<main[\s>]/g) ?? []).length;
      assert.equal(n, 1, `${n} <main> em ${relative(HTML, p)}`);
    }
  });

  it('cada página tem title, description, og:title, og:description e og:type', () => {
    for (const p of rotasHtml()) {
      const rel = relative(HTML, p);
      const h = readFileSync(p, 'utf8');
      const titulo = /<title>([^<]+)<\/title>/.exec(h)?.[1];
      assert.ok(titulo, `sem title em ${rel}`);
      for (const k of ['description', 'og:title', 'og:description', 'og:type']) {
        const v = meta(h, k);
        assert.equal(v.length, 1, `${k} em ${rel}: ${v.length}`);
        assert.ok(v[0].trim().length > 0, `${k} vazio em ${rel}`);
      }
    }
  });

  it('nenhum og:*, twitter:*, canonical nem og:image carrega .invalid ou localhost', () => {
    for (const p of rotasHtml()) {
      const h = readFileSync(p, 'utf8');
      const alvos = [...h.matchAll(/<meta (?:property|name)="(?:og|twitter):[^"]*" content="([^"]*)"/g)].map((m) => m[1]);
      alvos.push(...[...h.matchAll(/<link rel="canonical" href="([^"]*)"/g)].map((m) => m[1]));
      for (const v of alvos) assert.ok(!/\.invalid|localhost/.test(v), `${v} em ${relative(HTML, p)}`);
    }
  });

  it('og:image é a mesma regra em todas as páginas: ausente, ou absoluta e com o arquivo existente', () => {
    const imagens = rotasHtml().map((p) => meta(readFileSync(p, 'utf8'), 'og:image'));
    const com = imagens.filter((i) => i.length).length;
    assert.ok(com === 0 || com === imagens.length, `og:image em ${com} de ${imagens.length} páginas`);
    if (com) {
      assert.ok(existsSync(join(APP, 'public', 'img', OG_IMAGEM)));
      for (const [i] of imagens) assert.match(i, new RegExp(`^https?://[^/]+/img/${OG_IMAGEM}$`));
    }
  });

  it('com NEXT_PUBLIC_SITE_URL definida no build, og:url e og:image saem em todas as páginas', { skip: !process.env.NEXT_PUBLIC_SITE_URL && 'sem NEXT_PUBLIC_SITE_URL' }, () => {
    for (const p of rotasHtml()) {
      const h = readFileSync(p, 'utf8');
      assert.equal(meta(h, 'og:image').length, 1, relative(HTML, p));
      assert.ok(meta(h, 'og:url')[0].startsWith(process.env.NEXT_PUBLIC_SITE_URL.replace(/\/$/, '')), relative(HTML, p));
    }
  });
});

