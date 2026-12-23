import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readdirSync, readFileSync } from 'node:fs';
import { join } from 'node:path';

const dir = new URL('../public/img/', import.meta.url).pathname;

/** Lê o cabeçalho do WebP e diz se há canal alfa: VP8X (bit 4 das flags) ou VP8L (alpha_is_used). VP8 simples não tem. */
export function temAlfa(buf) {
  if (buf.length < 21 || buf.toString('latin1', 0, 4) !== 'RIFF' || buf.toString('latin1', 8, 12) !== 'WEBP') return null;
  const tipo = buf.toString('latin1', 12, 16);
  if (tipo === 'VP8X') return (buf[20] & 0x10) !== 0;
  if (tipo === 'VP8L') return buf[20] === 0x2f && (buf[24] & 0x10) !== 0; // bit 28 do fluxo: alpha_is_used
  if (tipo === 'VP8 ') return false;
  return null;
}

test('ilustrações WebP têm fundo transparente (canal alfa)', { todo: 'aguardando imagens transparentes' }, () => {
  const arquivos = readdirSync(dir).filter((n) => n.endsWith('.webp') && !n.startsWith('og-'));
  assert.ok(arquivos.length > 0, 'nenhum WebP em public/img');
  const sem = arquivos.filter((n) => temAlfa(readFileSync(join(dir, n))) !== true);
  assert.deepEqual(sem, [], `sem alfa: ${sem.join(', ')}`);
});
