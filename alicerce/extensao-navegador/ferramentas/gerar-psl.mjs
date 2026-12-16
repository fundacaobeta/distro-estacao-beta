// Gera src/psl-data.js a partir da Public Suffix List oficial (MPL-2.0).
// Uso: node ferramentas/gerar-psl.mjs <arquivo.dat|URL> [saida.js]
// Padrao da fonte: https://publicsuffix.org/list/public_suffix_list.dat
import { readFileSync, writeFileSync } from 'node:fs';
import { domainToASCII } from 'node:url';
import { createHash } from 'node:crypto';
import { fileURLToPath } from 'node:url';
import { dirname, join } from 'node:path';

const aqui = dirname(fileURLToPath(import.meta.url));
const fonte = process.argv[2] || 'https://publicsuffix.org/list/public_suffix_list.dat';
const saida = process.argv[3] || join(aqui, '..', 'src', 'psl-data.js');

const texto = /^https?:/.test(fonte)
  ? await (await fetch(fonte)).text()
  : readFileSync(fonte, 'utf8');
const versao = (texto.match(/^\/\/ VERSION: (.+)$/m) || [, 'desconhecida'])[1];
const commit = (texto.match(/^\/\/ COMMIT: (.+)$/m) || [, 'desconhecido'])[1];
const sha256 = createHash('sha256').update(texto).digest('hex');

const regras = [];
for (const linha of texto.split('\n')) {
  const l = linha.trim().split(/\s+/)[0];
  if (!l || l.startsWith('//')) continue;
  const excecao = l.startsWith('!');
  const corpo = excecao ? l.slice(1) : l;
  // Regras em Unicode viram punycode, como em URL.hostname.
  const ascii = corpo.split('.').map((p) => (p === '*' ? p : domainToASCII(p))).join('.');
  if (!ascii || ascii.includes('..')) continue;
  regras.push((excecao ? '!' : '') + ascii);
}

const cabecalho = `// Dados da Public Suffix List (https://publicsuffix.org/), licenca MPL-2.0.
// Arquivo gerado por ferramentas/gerar-psl.mjs. NAO EDITAR A MAO.
// Fonte: https://publicsuffix.org/list/public_suffix_list.dat
// VERSION: ${versao}
// COMMIT: ${commit}
// SHA256 do arquivo original: ${sha256}
// Este Source Code Form esta sujeito aos termos da Mozilla Public License, v. 2.0.
// Copia da licenca: https://mozilla.org/MPL/2.0/ (ver licencas/PSL-MPL-2.0.txt).
`;
writeFileSync(saida, `${cabecalho}export const PSL_VERSAO = ${JSON.stringify(versao)};\nexport const PSL_REGRAS = ${JSON.stringify(regras.join('\n'))}.split('\\n');\n`);
console.log(`${regras.length} regras, versao ${versao}, sha256 ${sha256} -> ${saida}`);
