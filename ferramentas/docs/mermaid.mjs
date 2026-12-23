#!/usr/bin/env node
// Valida a sintaxe dos blocos ```mermaid dos .md versionados. Sem rede.
// Uso: node ferramentas/docs/mermaid.mjs [arquivo.md ...]   (sem argumentos: todos os .md do git)
// Além do parser do mermaid, reprova `click`, `%%{init}%%` e HTML nos nós (o site define o tema).
// Sem node_modules (yarn install em ferramentas/docs), imprime `pulado` e sai com 0.
import { execFileSync } from "node:child_process";
import { readFileSync, existsSync } from "node:fs";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";
import { createRequire } from "node:module";

const AQUI = dirname(fileURLToPath(import.meta.url));
const RAIZ = resolve(AQUI, "../..");
const req = createRequire(join(AQUI, "package.json"));

function pular(motivo) {
  console.log(`pulado: ${motivo}`);
  console.log("RESUMO ok=0 falhou=0 pulado=1");
  process.exit(0);
}

if (!existsSync(join(AQUI, "node_modules/mermaid")) || !existsSync(join(AQUI, "node_modules/jsdom"))) {
  pular("dependências do validador de Mermaid ausentes (yarn install em ferramentas/docs)");
}

export function extrair(texto) {
  const linhas = texto.split("\n");
  const blocos = [];
  let atual = null;
  linhas.forEach((l, i) => {
    if (!atual) {
      const m = /^(\s*)(`{3,}|~{3,})\s*mermaid\s*$/.exec(l);
      if (m) atual = { cerca: m[2][0].repeat(m[2].length), inicio: i + 1, corpo: [] };
    } else if (l.trim().startsWith(atual.cerca) && l.trim().replace(/[`~]/g, "") === "") {
      blocos.push({ inicio: atual.inicio, texto: atual.corpo.join("\n") });
      atual = null;
    } else atual.corpo.push(l);
  });
  if (atual) blocos.push({ inicio: atual.inicio, texto: atual.corpo.join("\n"), aberto: true });
  return blocos;
}

function estilo(texto) {
  const erros = [];
  texto.split("\n").forEach((l, i) => {
    if (/^\s*click\s/.test(l)) erros.push([i + 1, "`click` não é permitido"]);
    if (/%%\{\s*init/.test(l)) erros.push([i + 1, "`%%{init}%%` não é permitido (o site define o tema)"]);
    if (/<\/?[a-zA-Z]/.test(l)) erros.push([i + 1, "HTML nos nós não é permitido"]);
  });
  return erros;
}

const { JSDOM } = req("jsdom");
const dom = new JSDOM("<!doctype html><body></body>");
globalThis.window = dom.window;
globalThis.document = dom.window.document;
for (const n of ["Element", "SVGElement", "HTMLElement", "Node", "DOMParser"]) globalThis[n] = dom.window[n]; // accTitle/accDescr usam Element
const mermaid = (await import(req.resolve("mermaid").replace(/\/dist\/.*$/, "/dist/mermaid.core.mjs"))).default;

let arquivos = process.argv.slice(2);
if (arquivos.length === 0) {
  try {
    arquivos = execFileSync("git", ["ls-files", "*.md"], { cwd: RAIZ, encoding: "utf8" }).split("\n").filter(Boolean);
  } catch {
    pular("git indisponível para listar os .md");
  }
}

let ok = 0, falhou = 0;
for (const arq of arquivos) {
  const caminho = resolve(RAIZ, arq);
  if (!existsSync(caminho)) continue;
  for (const b of extrair(readFileSync(caminho, "utf8"))) {
    const erros = [];
    if (b.aberto) erros.push([1, "bloco mermaid sem cerca de fechamento"]);
    for (const [n, msg] of estilo(b.texto)) erros.push([n, msg]);
    try {
      await mermaid.parse(b.texto);
    } catch (e) {
      const msg = String(e?.message ?? e);
      const m = /line (\d+)/.exec(msg);
      erros.push([m ? Number(m[1]) : 1, msg.split("\n")[0]]);
    }
    if (erros.length === 0) ok++;
    else {
      falhou++;
      for (const [n, msg] of erros) console.log(`erro ${arq}:${b.inicio + n}: ${msg}`);
    }
  }
}
console.log(`mermaid: ${ok} diagramas válidos, ${falhou} com erro`);
console.log(`RESUMO ok=${ok} falhou=${falhou} pulado=0`);
process.exit(falhou ? 1 : 0);
