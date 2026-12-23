import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readdirSync, openSync, readSync, closeSync } from 'node:fs';
import { join } from 'node:path';
import { APP } from './helpers.mjs';

// Diz se um WebP tem canal alfa lendo só o cabeçalho (RIFF/WEBP + VP8X, VP8L ou VP8), sem dependências.
function alfaDoWebp(caminho) {
  const fd = openSync(caminho, 'r');
  const b = Buffer.alloc(32);
  try { readSync(fd, b, 0, 32, 0); } finally { closeSync(fd); }
  if (b.toString('latin1', 0, 4) !== 'RIFF' || b.toString('latin1', 8, 12) !== 'WEBP') return { erro: 'não é RIFF/WEBP' };
  const tipo = b.toString('latin1', 12, 16);
  if (tipo === 'VP8X') return { tipo, alfa: (b[20] & 0x10) !== 0 }; // bit 4 das flags
  if (tipo === 'VP8L') return b[20] === 0x2f ? { tipo, alfa: ((b.readUInt32LE(21) >> 28) & 1) === 1 } : { erro: 'VP8L sem assinatura 0x2f' }; // alpha_is_used
  if (tipo === 'VP8 ') return { tipo, alfa: false };
  return { erro: `chunk desconhecido ${tipo}` };
}

// TODO(tasks.md T25): tirar o `todo` depois do merge das imagens transparentes.
test('as ilustrações WebP de public/img têm canal alfa (fundo transparente)', { todo: 'aguardando imagens transparentes' }, () => {
  const dir = join(APP, 'public', 'img');
  const arquivos = readdirSync(dir).filter((f) => f.endsWith('.webp') && !f.startsWith('og-')).sort();
  assert.ok(arquivos.length > 0, 'nenhum WebP em public/img');
  const sem = [];
  for (const f of arquivos) {
    const r = alfaDoWebp(join(dir, f));
    if (r.erro) sem.push(`${f}: ${r.erro}`);
    else if (!r.alfa) sem.push(`${f}: ${r.tipo} sem alfa`);
  }
  assert.deepEqual(sem, [], `sem transparência:\n${sem.join('\n')}`);
});
