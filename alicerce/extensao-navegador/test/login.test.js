import { test } from 'node:test';
import assert from 'node:assert/strict';
import { classificarLogin } from '../src/login.js';

test('Google OAuth', () => {
  const r = classificarLogin('https://accounts.google.com/o/oauth2/v2/auth?client_id=x&response_type=code&redirect_uri=https%3A%2F%2Fapp.exemplo.com.br%2Fcb');
  assert.deepEqual(r, { metodo: 'oauth', destino: 'exemplo.com.br' });
});

test('Microsoft: oauth2 e saml2', () => {
  assert.equal(classificarLogin('https://login.microsoftonline.com/common/oauth2/v2.0/authorize?client_id=1').metodo, 'oauth');
  assert.equal(classificarLogin('https://login.microsoftonline.com/tenant/saml2').metodo, 'sso');
});

test('Keycloak OIDC e SAML', () => {
  assert.equal(classificarLogin('https://sso.prefeitura.gov.br/realms/betim/protocol/openid-connect/auth?client_id=x').metodo, 'sso');
  assert.equal(classificarLogin('https://sso.prefeitura.gov.br/realms/betim/protocol/saml').metodo, 'sso');
});

test('SAMLRequest na query', () => {
  assert.equal(classificarLogin('https://idp.exemplo.com/entrar?SAMLRequest=abc').metodo, 'sso');
});

test('pedido OAuth generico exige response_type e client_id', () => {
  assert.equal(classificarLogin('https://auth.exemplo.com/authorize?response_type=code&client_id=a').metodo, 'oauth');
  assert.equal(classificarLogin('https://auth.exemplo.com/authorize?client_id=a').metodo, 'desconhecido');
  assert.equal(classificarLogin('https://auth.exemplo.com/pagina?client_id=a'), null);
});

test('paginas comuns e esquemas nao http nao sao login', () => {
  assert.equal(classificarLogin('https://www.google.com/search?q=oauth'), null);
  assert.equal(classificarLogin('https://exemplo.com/o/oauth2'), null);
  assert.equal(classificarLogin('chrome://oauth2'), null);
  assert.equal(classificarLogin('lixo'), null);
});

test('redirect_uri invalido ou IP nao vira destino', () => {
  assert.equal(classificarLogin('https://accounts.google.com/o/oauth2/auth?redirect_uri=http%3A%2F%2F10.0.0.1%2Fcb').destino, null);
  assert.equal(classificarLogin('https://accounts.google.com/o/oauth2/auth?redirect_uri=nada').destino, null);
});
