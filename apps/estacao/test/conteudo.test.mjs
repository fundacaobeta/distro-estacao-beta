import { test } from 'node:test';
import assert from 'node:assert/strict';
import { join } from 'node:path';
import { APP, RAIZ, gerarTemporario, ler, listar } from './helpers.mjs';

const todosGerados = () => {
  const { saida, dados, produto } = gerarTemporario();
  return [...listar(saida, (f) => /\.(mdx?|json)$/.test(f)), ...listar(produto), dados];
};
const escritosAMao = () => [
  ...listar(join(APP, 'conteudo-manual')),
  ...['app', 'components', 'lib'].flatMap((d) => listar(join(APP, d), (f) => /\.(tsx?|css)$/.test(f)))
];

test('nenhum caminho absoluto de máquina no conteúdo gerado nem no app', () => {
  const absolutos = [/\/Users\/[A-Za-z0-9._-]+\//, /\/home\/[a-z][a-z0-9._-]+\/(?:Dev|Documents|Downloads)/, /[A-Z]:\\Users\\/];
  for (const p of [...todosGerados(), ...escritosAMao()]) {
    const t = ler(p);
    assert.ok(!t.includes(RAIZ), `${p}: contém o caminho absoluto do repositório`);
    for (const re of absolutos) assert.ok(!re.test(t), `${p}: caminho absoluto ${re}`);
  }
});

test('nenhuma URL de rastreador, de fonte externa nem de CDN', () => {
  const proibidos = /(google-analytics|googletagmanager|doubleclick|facebook\.net|connect\.facebook|hotjar|plausible\.io|matomo|segment\.(io|com)|cloudflareinsights|clarity\.ms|fonts\.googleapis|fonts\.gstatic|cdn\.jsdelivr|unpkg\.com|cdnjs\.|static\.cloudflareinsights)/i;
  for (const p of [...todosGerados(), ...escritosAMao(), join(APP, 'wrangler.jsonc'), join(APP, 'next.config.mjs')]) {
    assert.ok(!proibidos.test(ler(p)), `${p}: URL de rastreador ou de terceiro`);
  }
});

test('o app não usa cookies nem scripts de terceiros', () => {
  for (const p of ['app', 'components', 'lib'].flatMap((d) => listar(join(APP, d), (f) => /\.tsx?$/.test(f)))) {
    const t = ler(p);
    assert.ok(!/document\.cookie|cookies\(\)|next\/script|<script/.test(t), `${p}: cookie ou script`);
  }
});

test('nenhum nome de pessoa nem de máquina específica no texto publicado', () => {
  for (const p of [...todosGerados(), ...escritosAMao()]) {
    const t = ler(p);
    assert.ok(!/danilo/i.test(t), `${p}: nome de pessoa`);
  }
  const { saida } = gerarTemporario();
  for (const p of listar(join(saida, 'pendrive'), (f) => /guia-/.test(f))) {
    const t = ler(p);
    assert.ok(!/Acer A515|A515|Aspire|Insyde|#6[78]\b/.test(t), `${p}: dado de máquina específica`);
  }
});

test('nenhuma frase afirma prova ou teste em máquina real', () => {
  const re = /(prova|provad[oa]|testad[oa]|validad[oa]|rodou|funciona)\s+(em|numa|nas|na)\s+m[áa]quinas?\s+(real|reais|física)/i;
  const campo = /validad[oa]s? em campo/i;
  const negacao = /\b(não|nenhum|nenhuma|0|ainda|sem|depende|produzir|primeira prova|nunca)\b/i;
  const permitidas = [/^- \*\*provado em máquina real:\*\*/i, /'Provado em máquina real'/, /^\s*\* /];
  for (const p of [...todosGerados(), ...escritosAMao()]) {
    for (const [i, linha] of ler(p).split('\n').entries()) {
      if (!re.test(linha) && !campo.test(linha)) continue;
      const ok = negacao.test(linha) || permitidas.some((r) => r.test(linha));
      assert.ok(ok, `${p}:${i + 1}: afirma prova em máquina real: ${linha.slice(0, 160)}`);
    }
  }
});

test('texto do leitor sem status de trabalho, preço, prazo nem parceria afirmada', () => {
  const status = /(em preparação|será revisad|versão de trabalho|ainda falta|conferência pendente|rascunho)/i;
  const preco = /R\$\s?\d|economia de|economiza|por mês|\bpreço\b/i;
  for (const p of escritosAMao()) {
    const t = ler(p);
    assert.ok(!status.test(t), `${p}: status de trabalho no texto do leitor`);
    assert.ok(!preco.test(t), `${p}: preço ou economia`);
    for (const linha of t.split('\n')) if (/parceria|apoio d[eo]|apoiad/i.test(linha)) assert.match(linha, /não/i, `${p}: parceria ou apoio sem negação: ${linha}`);
  }
});

test('Betim aparece como ambiente de homologação, não como cliente', () => {
  const t = ler(join(APP, 'conteudo-manual', 'produto', 'produto.mdx'));
  assert.match(t, /Betim é o ambiente de homologação/);
  for (const p of escritosAMao()) assert.ok(!/cliente d[ae] Betim|Betim,? (nosso )?cliente/i.test(ler(p)), p);
});

test('não há link de download de imagem nem de pendrive', () => {
  const download = /\.(iso|img|img\.xz|qcow2|raw)(\)|\s|"|'|$)/i;
  for (const p of [...todosGerados().filter((f) => /baixar/.test(f)), ...escritosAMao()]) {
    for (const m of ler(p).matchAll(/\]\((https?:\/\/[^)\s]+)\)/g)) assert.ok(!download.test(m[1]), `${p}: link de imagem ${m[1]}`);
  }
});

test('a privacidade diz o que o site realmente faz', () => {
  const t = ler(join(APP, 'app', '(site)', 'privacidade', 'page.tsx'));
  assert.match(t, /não coleta dados pessoais/);
  assert.match(t, /Não grava cookies/);
});
