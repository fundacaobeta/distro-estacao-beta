import { test } from 'node:test';
import assert from 'node:assert/strict';
import { etld1, dominioDaUrl } from '../src/psl.js';

test('etld1: casos comuns', () => {
  assert.equal(etld1('www.google.com'), 'google.com');
  assert.equal(etld1('a.b.c.exemplo.com'), 'exemplo.com');
  assert.equal(etld1('EXEMPLO.com.'), 'exemplo.com');
});

test('etld1: sufixos de varios rotulos (br)', () => {
  assert.equal(etld1('portal.prefeitura.gov.br'), 'prefeitura.gov.br');
  assert.equal(etld1('www.exemplo.com.br'), 'exemplo.com.br');
  assert.equal(etld1('gov.br'), null);
  assert.equal(etld1('mg.gov.br'), null);
  assert.equal(etld1('betim.mg.gov.br'), 'betim.mg.gov.br');
});

test('etld1: curingas e excecoes da PSL (ck)', () => {
  assert.equal(etld1('a.b.foo.ck'), 'b.foo.ck'); // *.ck
  assert.equal(etld1('foo.ck'), null);
  assert.equal(etld1('www.ck'), 'www.ck'); // !www.ck
  assert.equal(etld1('sub.www.ck'), 'www.ck');
});

test('etld1: secao privada separa inquilinos', () => {
  assert.equal(etld1('usuario.github.io'), 'usuario.github.io');
  assert.equal(etld1('github.io'), null);
});

// CA3 gestao/extensao-navegador
test('etld1: rejeita IP, host de um rotulo e lixo', () => {
  for (const h of ['127.0.0.1', '10.1.2.3', '[::1]', '::1', 'localhost', 'intranet', '', 'a..b.com', 'a b.com', null, undefined, 42]) {
    assert.equal(etld1(h), null, String(h));
  }
});

test('etld1: TLD desconhecido usa a regra implicita "*"', () => {
  assert.equal(etld1('app.exemplo.test'), 'exemplo.test');
});

test('etld1: IDN em punycode', () => {
  assert.equal(etld1(new URL('https://www.ex\u00e1mplo.com.br/').hostname), 'xn--exmplo-qta.com.br');
});

// CA3 gestao/extensao-navegador
test('dominioDaUrl: so http(s), sem caminho nem query', () => {
  assert.equal(dominioDaUrl('https://app.exemplo.com.br:8443/a/b?token=segredo#x'), 'exemplo.com.br');
  assert.equal(dominioDaUrl('chrome://settings'), null);
  assert.equal(dominioDaUrl('file:///etc/passwd'), null);
  assert.equal(dominioDaUrl('https://192.168.0.1/admin'), null);
  assert.equal(dominioDaUrl('isto nao e url'), null);
});
