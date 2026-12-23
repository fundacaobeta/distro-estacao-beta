import { test } from 'node:test';
import assert from 'node:assert/strict';
import { existsSync, readdirSync } from 'node:fs';
import { join } from 'node:path';
import { APP, gerarTemporario, ler, listar } from './helpers.mjs';

const NOMES = ['hero-estacao', 'edicao-lite', 'edicao-comum', 'edicao-escolar', 'edicao-workstation', 'seguranca', 'instalador', 'pendrive', 'windows-convivencia', 'hardware-antigo'];

test('o componente Imagem usa o arquivo se existe e senão um bloco da marca, sem imagem quebrada', () => {
  const t = ler(join(APP, 'components', 'Imagem.tsx'));
  assert.match(t, /temImagem\(`\$\{nome\}\.webp`\)/);
  assert.match(t, /data-fallback="imagem"/);
  assert.match(t, /aria-label=\{alt\}/);
  assert.match(t, /alt=\{alt\}/);
  assert.match(t, /loading=\{prioridade \? 'eager' : 'lazy'\}/);
});

test('o sync lista as imagens presentes em public/img (e só as que existem)', () => {
  const { base } = gerarTemporario();
  const lista = JSON.parse(ler(join(base, 'imagens.json')));
  const reais = readdirSync(join(APP, 'public', 'img')).filter((f) => /\.(webp|png)$/.test(f)).sort();
  assert.deepEqual(lista, reais);
});

test('as imagens fixas da Estação existem e cada uma é usada no site', () => {
  const fontes = [...listar(join(APP, 'app'), (f) => /\.tsx$/.test(f)), ...listar(join(APP, 'components'), (f) => /\.tsx$/.test(f)), ...listar(join(APP, 'conteudo-manual'), (f) => /\.mdx$/.test(f))].map(ler).join('\n');
  for (const n of NOMES) {
    assert.ok(existsSync(join(APP, 'public', 'img', `${n}.webp`)), `falta ${n}.webp`);
    const usada = fontes.includes(`"${n}"`) || (n.startsWith('edicao-') && fontes.includes('`edicao-${'));
    assert.ok(usada, `${n} não é usada`);
  }
  assert.ok(existsSync(join(APP, 'public', 'img', 'og-estacao.png')));
});

test('toda <Imagem> e todo <img> do app tem alt descritivo', () => {
  const arqs = [...listar(join(APP, 'app'), (f) => /\.tsx$/.test(f)), ...listar(join(APP, 'components'), (f) => /\.tsx$/.test(f)), ...listar(join(APP, 'lib'), (f) => /\.tsx$/.test(f)), ...listar(join(APP, 'conteudo-manual'), (f) => /\.mdx$/.test(f))];
  const sem = [];
  for (const f of arqs) {
    const t = ler(f);
    for (const m of t.matchAll(/<(Imagem|img)\b[^>]*?\/?>/gs)) {
      const tag = m[0];
      const alt = /\balt=(?:"([^"]*)"|\{[^}]+\})/.exec(tag);
      if (!alt) { sem.push(`${f.replace(APP, '')}: sem alt`); continue; }
      if (m[1] === 'Imagem' && alt[1] !== undefined && alt[1].length < 20) sem.push(`${f.replace(APP, '')}: alt curto`);
    }
  }
  assert.deepEqual(sem, []);
});

test('o Open Graph só aponta para og-estacao.png se o arquivo existir no build', () => {
  const t = ler(join(APP, 'lib', 'metadados.ts'));
  assert.match(t, /temImagem\(IMAGEM\)/);
  assert.match(t, /const IMAGEM = 'og-estacao\.png'/);
  assert.match(t, /\/img\/\$\{IMAGEM\}/);
});

test('a home tem hero, botões Testar e Documentação e cartões de edição com imagem', () => {
  const t = ler(join(APP, 'app', '(site)', 'page.tsx'));
  assert.match(t, /nome="hero-estacao"/);
  assert.match(t, /href="\/testar"/);
  assert.match(t, /href="\/docs"/);
  assert.match(t, /edicao-\$\{e\.nome\.toLowerCase\(\)\}/);
});
