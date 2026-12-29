// O svg do Mermaid vira decorativo; o nome acessível fica no contêiner.
import { describe, it } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { svgDecorativo } from '../lib/svg-mermaid.mjs';

const SVG = '<svg xmlns="http://www.w3.org/2000/svg" id="m1" role="graphics-document document" aria-roledescription="flowchart-v2" viewBox="0 0 10 10"><g role="presentation"></g></svg>';

describe('svgDecorativo', () => {
  it('tira role e aria-roledescription e marca aria-hidden', () => {
    const tag = svgDecorativo(SVG).match(/<svg\b[^>]*>/)[0];
    assert.match(tag, /aria-hidden="true"/);
    assert.doesNotMatch(tag, /\srole=/);
    assert.doesNotMatch(tag, /aria-roledescription/);
    assert.match(tag, /viewBox="0 0 10 10"/);
  });
  it('não mexe no conteúdo interno', () => {
    assert.ok(svgDecorativo(SVG).includes('<g role="presentation"></g>'));
  });
  it('o componente usa o helper e mantém o contêiner com nome', () => {
    const c = readFileSync(new URL('../components/Mermaid.tsx', import.meta.url), 'utf8');
    assert.match(c, /svgDecorativo\(/);
    assert.match(c, /role="img"\s+aria-label=\{rotulo\}/);
  });
});
