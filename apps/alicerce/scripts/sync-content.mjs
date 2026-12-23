// Gera content/docs/** (documentação em /docs: Markdown, MDX e meta.json), content/produto/** (páginas de produto, copiadas
// de conteudo-manual/produto), lib/alicerce-data.json, lib/versao.json, lib/imagens.json
// (lista das imagens presentes em public/img) a partir do próprio repositório.
// Fonte única da parte técnica: docs/specs, docs/adr, ROADMAP, READMEs e ESTUDOs, config/ e lab/. Nada disso é escrito à mão.
// As páginas de produto são escritas à mão em conteudo-manual/ e só recebem dados vivos por marcadores {/* SYNC:... */}
// (níveis de prova, contagens, versão, novidades da versão).
// Usa só a biblioteca padrão do Node. Caminhos sempre relativos à raiz do repositório (a raiz é achada pelo local deste arquivo).
import { cpSync, existsSync, mkdirSync, readFileSync, readdirSync, rmSync, statSync, writeFileSync } from 'node:fs';
import { execFileSync } from 'node:child_process';
import { dirname, join, posix, relative, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const APP = resolve(dirname(fileURLToPath(import.meta.url)), '..');
const REPO = resolve(APP, '..', '..');
const SAIDA = join(APP, 'content', 'docs');
const DADOS = join(APP, 'lib', 'alicerce-data.json');
const SAIDA_PRODUTO = join(APP, 'content', 'produto');
const VERSAO_JSON = join(APP, 'lib', 'versao.json');
const IMAGENS_JSON = join(APP, 'lib', 'imagens.json');
const PUBLIC_IMG = join(APP, 'public', 'img');
const MANUAL = join(APP, 'conteudo-manual');
/** Versão usada quando o arquivo VERSION da raiz do repositório ainda não existe. */
export const VERSAO_PADRAO = '0.1.0';
export const GITHUB = 'https://github.com/fundacaobeta/distro-estacao-beta';

const DOMINIOS = [
  { id: 'identidade', titulo: 'Identidade', icon: 'KeyRound' },
  { id: 'gestao', titulo: 'Gestão', icon: 'ClipboardList' },
  { id: 'servidores', titulo: 'Servidores', icon: 'Server' },
  { id: 'seguranca', titulo: 'Segurança', icon: 'ShieldCheck' }
];
const IDS_DOMINIO = DOMINIOS.map((d) => d.id);

// ADRs de produto que o leitor do Alicerce precisa (as demais ficam no GitHub).
const ADRS_PRODUTO = [
  'nome-do-ecossistema',
  'dois-sites-estacao-e-alicerce',
  'custo-zero-de-licenca',
  'desenvolver-o-minimo',
  'produto-nacional-betim-homologacao',
  'equipe-ia-e-comunidade',
  'monorepo'
];

// Estudos e leituras técnicas: arquivo no repositório, domínio do site, título.
const ESTUDOS = [
  ['identidade', 'alicerce/identidade/README.md', 'Identidade: visão geral da pasta'],
  ['identidade', 'alicerce/identidade/laboratorio-ad/README.md', 'Laboratório do Samba AD e do Keycloak'],
  ['identidade', 'alicerce/identidade/laboratorio-ad/ESTUDO.md', 'Estudo: Samba AD, Keycloak, SSSD e revogação'],
  ['gestao', 'alicerce/control/README.md', 'BETA Control: visão geral da pasta'],
  ['gestao', 'alicerce/control/poc/README.md', 'BETA Control: prova de conceito com Fleet Free'],
  ['gestao', 'alicerce/control/poc/ESTUDO.md', 'Estudo: Fleet Free e OpenUEM'],
  ['gestao', 'alicerce/agente/README.md', 'BETA Agente: como compilar e usar'],
  ['gestao', 'alicerce/agente/RESULTADOS.md', 'BETA Agente: resultados medidos'],
  ['gestao', 'alicerce/extensao-navegador/README.md', 'Extensão de navegador: como funciona'],
  ['gestao', 'alicerce/extensao-navegador/RESULTADOS.md', 'Extensão de navegador: resultados medidos'],
  ['gestao', 'config/README.md', 'Contrato do tenant (beta.tenant/v1)'],
  ['gestao', 'config/assinatura/README.md', 'Assinatura do pacote do tenant'],
  ['gestao', 'config/assinatura/ESTUDO.md', 'Estudo: assinatura com minisign e segredos com age'],
  ['gestao', 'config/renderizadores/README.md', 'Renderizadores do tenant'],
  ['gestao', 'config/renderizadores/ESTUDO.md', 'Estudo: renderizadores do tenant'],
  ['gestao', 'alicerce/infra/README.md', 'Módulos OpenTofu: visão geral'],
  ['gestao', 'alicerce/infra/ESTUDO.md', 'Estudo: OpenTofu em laboratório'],
  ['servidores', 'alicerce/servidor/README.md', 'Servidor: visão geral da pasta'],
  ['servidores', 'alicerce/servidor/poc/README.md', 'Dokploy: prova de conceito'],
  ['servidores', 'alicerce/servidor/poc/ESTUDO.md', 'Estudo: Dokploy só com o núcleo Apache-2.0'],
  ['servidores', 'alicerce/servidor/imagem/README.md', 'Imagem do servidor: como construir'],
  ['servidores', 'alicerce/servidor/imagem/ESTUDO.md', 'Estudo: imagem do servidor e endurecimento'],
  ['servidores', 'alicerce/workspace/README.md', 'BETA Workspace: visão geral da pasta'],
  ['servidores', 'alicerce/workspace/poc/README.md', 'BETA Workspace: prova de conceito'],
  ['servidores', 'alicerce/workspace/poc/ESTUDO.md', 'Estudo: Stalwart, Nextcloud e Jitsi'],
  ['servidores', 'alicerce/senhas/README.md', 'Gerenciador de senhas: visão geral'],
  ['servidores', 'alicerce/senhas/ESTUDO.md', 'Estudo: Vaultwarden e Bitwarden nas estações'],
  ['servidores', 'alicerce/dns/README.md', 'DNS: visão geral da pasta'],
  ['servidores', 'lab/dns/README.md', 'Laboratório de DNS: Blocky e Unbound'],
  ['seguranca', 'lab/deteccao/README.md', 'Laboratório de detecção'],
  ['seguranca', 'lab/deteccao/ESTUDO.md', 'Estudo: Wazuh e CrowdSec'],
  ['seguranca', 'lab/deteccao/wazuh5/README.md', 'Wazuh 5: laboratório'],
  ['seguranca', 'lab/antivirus/README.md', 'Laboratório de antivírus'],
  ['seguranca', 'lab/antivirus/ESTUDO.md', 'Estudo: ClamAV nos pontos de passagem']
];

/** Categoria de uma leitura do repositório na documentação: estudos e medições, guias (como rodar) ou referência (o que é). */
export function categoriaDe(rel) {
  if (/(^|\/)(ESTUDO|RESULTADOS)\.md$/.test(rel)) return 'estudos';
  if (/\/(poc|laboratorio-ad|imagem|wazuh5)\/README\.md$/.test(rel) || /^lab\//.test(rel) || rel === 'alicerce/agente/README.md') return 'guias';
  return 'referencia';
}

// Contratos legíveis por máquina, mostrados na Referência como código: arquivo, domínio, título, linguagem.
const CONTRATOS = [
  ['gestao', 'alicerce/agente/contrato/beta.telemetria.v1.schema.json', 'Esquema da telemetria (beta.telemetria/v1)', 'json', 'Contrato do BETA Agente. Recusa campos que identifiquem pessoas, como URL, título de página, e-mail e usuário.'],
  ['gestao', 'config/esquema/tenant.v1.schema.yaml', 'Esquema do tenant (beta.tenant/v1)', 'yaml', 'Contrato do repositório de configuração de cada prefeitura.']
];

export const NIVEIS = {
  documento: 'Só documento',
  conteiner: 'Provado em contêiner',
  'maquina-real': 'Provado em máquina real',
  bloqueado: 'Bloqueado',
  outro: 'Ver o texto do ROADMAP'
};

const ler = (rel) => readFileSync(join(REPO, rel), 'utf8').replace(/\r\n/g, '\n');
const existe = (rel) => existsSync(join(REPO, rel));
const escreve = (rel, texto) => {
  const alvo = join(SAIDA, rel);
  mkdirSync(dirname(alvo), { recursive: true });
  writeFileSync(alvo, texto);
};
const subpastas = (rel) =>
  existe(rel) ? readdirSync(join(REPO, rel), { withFileTypes: true }).filter((e) => e.isDirectory()).map((e) => e.name).sort() : [];

/** Texto YAML seguro para o cabeçalho (JSON é YAML válido). */
const y = (s) => JSON.stringify(String(s));

function cabecalho({ title, description, icon }) {
  const linhas = ['---', `title: ${y(title)}`];
  if (description) linhas.push(`description: ${y(description)}`);
  if (icon) linhas.push(`icon: ${y(icon)}`);
  linhas.push('---', '');
  return linhas.join('\n');
}

/** Tira marcação Markdown de um trecho curto. */
function textoPuro(s) {
  return s
    .replace(/!?\[([^\]]*)\]\([^)]*\)/g, '$1')
    .replace(/[`*]/g, '')
    .replace(/<[^>]+>/g, '')
    .replace(/\s+/g, ' ')
    .trim();
}

function resumo(corpo, max = 220) {
  const blocos = corpo.split(/\n{2,}/);
  for (const b of blocos) {
    const t = b.trim();
    if (!t || /^(#|\||```|[-*] |\d+\. |>|---)/.test(t)) continue;
    const p = textoPuro(t);
    if (p.length < 20) continue;
    if (p.length <= max) return p;
    const corte = p.slice(0, max).replace(/\s+\S*$/, '');
    return `${corte}…`;
  }
  return '';
}

/** Primeiro título "# ..." e o corpo sem ele. */
function separaTitulo(md) {
  const m = md.match(/^# (.+)\n/m);
  if (!m) return { titulo: '', corpo: md };
  return { titulo: m[1].trim(), corpo: md.replace(m[0], '').replace(/^\n+/, '') };
}

// ---------------------------------------------------------------- rotas

/** caminho do repositório -> rota do site */
const rotas = new Map();
const registra = (rel, rota) => rotas.set(rel, rota);

const slugDe = (rel) =>
  rel
    .replace(/\.md$/, '')
    .replace(/^alicerce\//, '')
    .replace(/[^A-Za-z0-9]+/g, '-')
    .replace(/^-|-$/g, '')
    .toLowerCase();

// ---------------------------------------------------------------- reescrita de links

function urlGithub(rel, ehPasta) {
  return `${GITHUB}/${ehPasta ? 'tree' : 'blob'}/main/${rel}`;
}

function reescreveLink(alvo, deRel) {
  if (/^(https?:|mailto:|tel:)/i.test(alvo)) return { tipo: 'externo', url: alvo };
  if (alvo.startsWith('#')) return { tipo: 'ancora', url: alvo };
  const [caminho, ancora] = alvo.split('#');
  const absoluto = posix.normalize(posix.join(posix.dirname(deRel), decodeURIComponent(caminho)));
  const rel = absoluto.replace(/\/$/, '');
  if (rel.startsWith('..')) return { tipo: 'sumiu' };
  const sufixo = ancora ? `#${ancora}` : '';
  if (rotas.has(rel)) return { tipo: 'rota', url: rotas.get(rel) + sufixo };
  if (!existe(rel)) return { tipo: 'sumiu' };
  const ehPasta = statSync(join(REPO, rel)).isDirectory();
  return { tipo: 'github', url: urlGithub(rel, ehPasta) };
}

/**
 * Prepara um texto do repositório para o site: reescreve links relativos (rota do site, GitHub ou texto puro),
 * troca imagens por link e escapa "<" que abriria um elemento HTML. Blocos de código ficam intactos.
 */
export function preparaMarkdown(md, deRel, { mdx = false } = {}) {
  const saida = [];
  let cerca = null;
  for (const linha of md.split('\n')) {
    const abre = linha.match(/^\s*(```+|~~~+)/);
    if (abre) {
      if (!cerca) cerca = abre[1][0];
      else if (abre[1][0] === cerca) cerca = null;
      saida.push(linha);
      continue;
    }
    if (cerca) {
      saida.push(linha);
      continue;
    }
    // Código em linha vira marcador, para que links com texto em código (`[`x`](y)`) e códigos com colchetes não se misturem.
    const codigos = [];
    let t = linha.replace(/`+[^`]*`+/g, (c) => {
      codigos.push(c);
      return `\u0001${codigos.length - 1}\u0002`;
    });
    t = t.replace(/(!?)\[([^\]]*)\]\(<?([^)\s>]+)>?(?:\s+"[^"]*")?\)/g, (todo, img, texto, alvo) => {
      const r = reescreveLink(alvo, deRel);
      if (r.tipo === 'sumiu') return texto || alvo;
      return `[${texto || (img ? 'imagem' : alvo)}](${r.url})`;
    });
    t = t.replace(/<(?!https?:|mailto:)(?=[A-Za-z/!])/g, '&lt;');
    if (mdx) t = t.replace(/\{/g, '&#123;').replace(/\}/g, '&#125;');
    const nova = [t.replace(/\u0001(\d+)\u0002/g, (_, i) => codigos[Number(i)])];
    saida.push(nova.join(''));
  }
  return saida.join('\n');
}

/** Texto curto que vai dentro de MDX gerado (tabelas e listas). */
function mdxSeguro(s) {
  return s
    .split(/(`+[^`]*`+)/)
    .map((p, i) => (i % 2 === 1 ? p : p.replace(/</g, '&lt;').replace(/\{/g, '&#123;').replace(/\}/g, '&#125;')))
    .join('');
}

// ---------------------------------------------------------------- leitura do repositório

function lerAdr(dominio, arquivo) {
  const rel = `docs/adr/${dominio}/${arquivo}`;
  const md = ler(rel);
  const { titulo, corpo } = separaTitulo(md);
  const campo = (nome) => md.match(new RegExp(`^- \\*\\*${nome}:\\*\\*\\s*(.+)$`, 'm'))?.[1].trim();
  let status = campo('Status');
  if (!status) status = md.match(/^## Status\s*\n+(.+)/m)?.[1].trim() ?? 'Sem status';
  const classe = /^Aceito \(delegado\)/i.test(status)
    ? 'aceito-delegado'
    : /^Aceito/i.test(status)
      ? 'aceito'
      : /^Proposto/i.test(status)
        ? 'proposto'
        : /^Substitu/i.test(status)
          ? 'substituido'
          : 'outro';
  const slug = arquivo.replace(/\.md$/, '');
  return { rel, dominio, slug, titulo: textoPuro(titulo), corpo, status, classe, data: campo('Data') ?? '', rota: `/docs/especificacoes/decisoes/${dominio}/${slug}` };
}

function lerSpecs() {
  const specs = [];
  for (const d of IDS_DOMINIO) {
    for (const f of subpastas(`docs/specs/${d}`)) {
      const base = `docs/specs/${d}/${f}`;
      if (!existe(`${base}/spec.md`)) continue;
      const spec = { dominio: d, feature: f, id: `${d}/${f}`, base, rota: `/docs/especificacoes/${d}/${f}`, arquivos: {} };
      for (const [arq, sufixo] of [['spec.md', ''], ['plan.md', '/plano'], ['tasks.md', '/tarefas']]) {
        if (existe(`${base}/${arq}`)) {
          registra(`${base}/${arq}`, `${spec.rota}${sufixo}`);
          spec.arquivos[arq] = `${base}/${arq}`;
        }
      }
      const { titulo, corpo } = separaTitulo(ler(`${base}/spec.md`));
      spec.titulo = textoPuro((titulo.split(/\s+—\s+/)[1] ?? titulo).trim());
      spec.corpo = corpo;
      specs.push(spec);
    }
  }
  return specs;
}

function nivelDe(estado) {
  const e = estado.toLowerCase();
  if (e.startsWith('só documento')) return 'documento';
  if (e.startsWith('bloqueado')) return 'bloqueado';
  if (e.startsWith('provado em máquina real')) return 'maquina-real';
  if (e.startsWith('protótipo provado em contêiner')) return 'conteiner';
  return 'outro';
}

function lerRoadmap() {
  const md = ler('docs/specs/ROADMAP.md');
  const linhas = md.split('\n');
  let onda = '';
  const itens = [];
  for (const l of linhas) {
    const h = l.match(/^## (Onda \d+: .+)$/);
    if (h) {
      onda = h[1];
      continue;
    }
    const m = l.match(/^\| \[([^\]]+)\]\([^)]*\) \| (.*?) \| (.*) \|$/);
    if (m && onda) itens.push({ id: m[1], onda, dependeDe: m[2], estado: m[3] });
  }
  const resumoLinha = md.split('\n').find((l) => l.startsWith('Resumo (')) ?? '';
  let data = '';
  try {
    data = execFileSync('git', ['log', '-1', '--format=%cs', '--', 'docs/specs/ROADMAP.md'], { cwd: REPO, encoding: 'utf8', stdio: ['ignore', 'pipe', 'ignore'] }).trim();
  } catch {
    data = '';
  }
  return { itens, resumo: resumoLinha, data };
}

// ---------------------------------------------------------------- geração

function limpaSaida() {
  rmSync(SAIDA, { recursive: true, force: true });
  rmSync(SAIDA_PRODUTO, { recursive: true, force: true });
  mkdirSync(SAIDA, { recursive: true });
  mkdirSync(SAIDA_PRODUTO, { recursive: true });
  mkdirSync(dirname(DADOS), { recursive: true });
}

function copiaManual() {
  if (existsSync(join(MANUAL, 'docs'))) cpSync(join(MANUAL, 'docs'), SAIDA, { recursive: true });
  if (existsSync(join(MANUAL, 'produto'))) cpSync(join(MANUAL, 'produto'), SAIDA_PRODUTO, { recursive: true });
}

/** Versão do produto: o arquivo VERSION da raiz, se existir e for válido; senão a constante. */
function lerVersao() {
  if (existe('VERSION')) {
    const v = ler('VERSION').trim();
    if (/^\d+\.\d+\.\d+(?:[-+][0-9A-Za-z.-]+)?$/.test(v)) return v;
  }
  return VERSAO_PADRAO;
}

function listaMdx(arquivos) {
  const out = [];
  const anda = (dir) => {
    for (const e of readdirSync(dir, { withFileTypes: true })) {
      const p = join(dir, e.name);
      if (e.isDirectory()) anda(p);
      else if (/\.mdx$/.test(e.name)) out.push(p);
    }
  };
  anda(arquivos);
  return out;
}

export function sincroniza() {
  limpaSaida();
  copiaManual();

  const specs = lerSpecs();
  const roadmap = lerRoadmap();

  // ADRs
  const adrs = [];
  for (const d of [...IDS_DOMINIO, 'produto']) {
    const lista = d === 'produto' ? ADRS_PRODUTO.map((s) => `${s}.md`).filter((a) => existe(`docs/adr/produto/${a}`)) : readdirSync(join(REPO, 'docs/adr', d)).filter((a) => a.endsWith('.md') && a !== 'README.md').sort();
    for (const a of lista) {
      const adr = lerAdr(d, a);
      registra(adr.rel, adr.rota);
      adrs.push(adr);
    }
  }
  // Rotas para os ADRs que não entram no site (ficam no GitHub) são resolvidas por reescreveLink.

  // Estudos
  const estudos = [];
  const usados = new Set();
  for (const [dominio, rel, titulo] of ESTUDOS) {
    if (!existe(rel)) continue;
    const categoria = categoriaDe(rel);
    let slug = slugDe(rel);
    while (usados.has(`${categoria}/${dominio}/${slug}`)) slug += '-2';
    usados.add(`${categoria}/${dominio}/${slug}`);
    const rota = `/docs/${categoria}/${dominio}/${slug}`;
    registra(rel, rota);
    estudos.push({ dominio, rel, titulo, slug, rota, categoria });
  }
  // contratos legíveis por máquina (esquemas), mostrados como código na Referência
  const contratos = [];
  for (const [dominio, rel, titulo, linguagem, descricao] of CONTRATOS) {
    if (!existe(rel)) continue;
    const slug = slugDe(rel);
    const rota = `/docs/referencia/${dominio}/${slug}`;
    registra(rel, rota);
    contratos.push({ dominio, rel, titulo, linguagem, descricao, slug, rota });
  }
  registra('docs/specs/ROADMAP.md', '/docs/especificacoes/estado');
  registra('CONTRIBUTING.md', '/docs/guias/contribuir');

  const paginas = {}; // rota -> metadados para o rodapé e as etiquetas

  // roadmap por spec
  const nivelPorId = new Map();
  const roadmapSpecs = [];
  for (const s of specs) {
    const r = roadmap.itens.find((i) => i.id === s.id);
    if (!r) continue;
    const estadoTexto = preparaMarkdown(r.estado, 'docs/specs/ROADMAP.md');
    const nivel = nivelDe(r.estado);
    nivelPorId.set(s.id, { nivel, estado: estadoTexto });
    roadmapSpecs.push({ id: s.id, dominio: s.dominio, feature: s.feature, titulo: s.titulo, onda: r.onda, nivel, estado: estadoTexto, dependeDe: preparaMarkdown(r.dependeDe, 'docs/specs/ROADMAP.md'), rota: s.rota });
  }

  // páginas de spec, plano e tarefas
  for (const s of specs) {
    const pastaRel = `especificacoes/${s.dominio}/${s.feature}`;
    const nv = nivelPorId.get(s.id);
    const paginasSpec = [];
    for (const [arq, nome, prefixo, sufixo] of [
      ['spec.md', 'index', 'Spec', ''],
      ['plan.md', 'plano', 'Plano', '/plano'],
      ['tasks.md', 'tarefas', 'Tarefas', '/tarefas']
    ]) {
      const rel = s.arquivos[arq];
      if (!rel) continue;
      const { corpo } = separaTitulo(ler(rel));
      const titulo = arq === 'spec.md' ? s.titulo : `${prefixo}: ${s.titulo}`;
      const descricao = arq === 'spec.md' ? resumo(corpo.replace(/^## .*\n/gm, '')) || `Spec ${s.id}` : `${prefixo} de ${s.id}`;
      escreve(`${pastaRel}/${nome}.md`, `${cabecalho({ title: titulo, description: descricao })}${preparaMarkdown(corpo, rel)}\n`);
      paginas[s.rota + sufixo] = { tipo: { 'spec.md': 'spec', 'plan.md': 'plano', 'tasks.md': 'tarefas' }[arq], dominio: s.dominio, id: s.id, fonte: rel, nivel: nv?.nivel ?? null, estado: nv?.estado ?? null };
      paginasSpec.push(nome);
    }
    escreve(`${pastaRel}/meta.json`, `${JSON.stringify({ title: s.titulo, pages: paginasSpec }, null, 2)}\n`);
  }

  // estudos, guias e referência (leituras do repositório)
  for (const e of estudos) {
    const { corpo } = separaTitulo(ler(e.rel));
    escreve(`${e.categoria}/${e.dominio}/${e.slug}.md`, `${cabecalho({ title: e.titulo, description: `Texto do repositório: ${e.rel}` })}${preparaMarkdown(corpo, e.rel)}\n`);
    paginas[e.rota] = { tipo: 'estudo', dominio: e.dominio, fonte: e.rel, categoria: e.categoria };
  }
  for (const c of contratos) {
    const texto = ler(c.rel).trimEnd();
    escreve(`referencia/${c.dominio}/${c.slug}.md`, `${cabecalho({ title: c.titulo, description: c.descricao })}Arquivo de origem: \`${c.rel}\`. O texto abaixo é uma cópia, gerada a cada build.\n\n\`\`\`${c.linguagem}\n${texto}\n\`\`\`\n`);
    paginas[c.rota] = { tipo: 'contrato', dominio: c.dominio, fonte: c.rel, categoria: 'referencia' };
  }

  // ADRs
  for (const a of adrs) {
    const proposta = a.classe === 'proposto';
    const titulo = proposta ? `${a.titulo} (proposta)` : a.titulo;
    const descricao = `ADR ${a.dominio}: status ${a.status}`;
    escreve(`especificacoes/decisoes/${a.dominio}/${a.slug}.md`, `${cabecalho({ title: titulo, description: descricao })}${preparaMarkdown(a.corpo, a.rel)}\n`);
    paginas[a.rota] = { tipo: 'adr', dominio: a.dominio, fonte: a.rel, status: a.status, classe: a.classe, data: a.data };
  }

  // meta.json das pastas geradas. As seis seções da documentação são "raízes": cada uma vira uma aba da barra lateral.
  const escreveMeta = (rel, meta) => escreve(`${rel}/meta.json`, `${JSON.stringify(meta, null, 2)}\n`);
  const manual = (rel) => existsSync(join(MANUAL, 'docs', rel));
  escreve('meta.json', `${JSON.stringify({ title: 'Documentação', pages: ['index', 'comecar', 'guias', 'conceitos', 'referencia', 'especificacoes', 'estudos'] }, null, 2)}\n`);
  escreveMeta('comecar', { title: 'Começar', description: 'Por onde entrar e como testar hoje', icon: 'Rocket', root: true, pages: ['index', 'testar'] });
  escreveMeta('conceitos', { title: 'Conceitos', description: 'Como o Alicerce funciona por dentro', icon: 'Lightbulb', root: true, pages: ['index', 'arquitetura', 'pecas', 'glossario'] });
  escreveMeta('especificacoes', { title: 'Decisões e especificações', description: 'ADRs e specs, por assunto, com status', icon: 'Scale', root: true, pages: ['index', 'estado', ...IDS_DOMINIO, 'decisoes'] });
  const porCategoria = (c) => estudos.filter((e) => e.categoria === c);
  const dominiosCom = (c, extra = []) => IDS_DOMINIO.filter((d) => porCategoria(c).some((e) => e.dominio === d) || extra.some((x) => x.dominio === d));
  const paginasManuais = (c) => (c === 'guias' ? ['baixar', 'contribuir'] : []);
  const meta = {
    guias: { title: 'Guias', description: 'Instalar, subir laboratórios, compilar, verificar', icon: 'BookOpenCheck' },
    referencia: { title: 'Referência', description: 'Esquemas, contratos e módulos', icon: 'Braces' },
    estudos: { title: 'Estudos e medições', description: 'O que foi medido e como', icon: 'FlaskConical' }
  };
  for (const c of ['guias', 'referencia', 'estudos']) {
    const doms = dominiosCom(c, c === 'referencia' ? contratos : []);
    escreveMeta(c, { ...meta[c], root: true, pages: ['index', ...paginasManuais(c), ...doms] });
    for (const d of doms) {
      const dom = DOMINIOS.find((x) => x.id === d);
      const paginasDom = [...porCategoria(c).filter((e) => e.dominio === d).map((e) => e.slug), ...(c === 'referencia' ? contratos.filter((x) => x.dominio === d).map((x) => x.slug) : [])];
      escreveMeta(`${c}/${d}`, { title: dom.titulo, icon: dom.icon, pages: paginasDom });
    }
  }
  for (const d of DOMINIOS) {
    const features = specs.filter((s) => s.dominio === d.id).map((s) => s.feature);
    escreveMeta(`especificacoes/${d.id}`, { title: d.titulo, icon: d.icon, pages: ['index', ...features] });
  }
  for (const d of [...DOMINIOS, { id: 'produto', titulo: 'Produto' }]) {
    escreveMeta(`especificacoes/decisoes/${d.id}`, { title: d.titulo, pages: adrs.filter((a) => a.dominio === d.id).map((a) => a.slug) });
  }
  escreveMeta('especificacoes/decisoes', { title: 'Decisões (ADRs)', icon: 'Scale', pages: ['index', ...IDS_DOMINIO, 'produto'] });
  void manual;

  // índice das decisões
  const rotuloStatus = (a) => (a.classe === 'proposto' ? `**Proposta.** ${mdxSeguro(a.status)}` : mdxSeguro(a.status));
  const linhasAdr = (lista) => ['| Decisão | Data | Status |', '|---|---|---|', ...lista.map((a) => `| [${mdxSeguro(a.titulo)}](${a.rota}) | ${a.data} | ${rotuloStatus(a)} |`)].join('\n');
  const blocosAdr = [...DOMINIOS, { id: 'produto', titulo: 'Produto (as que afetam o Alicerce)' }]
    .map((d) => `## ${d.titulo}\n\n${linhasAdr(adrs.filter((a) => a.dominio === d.id))}\n`)
    .join('\n');
  escreve(
    'especificacoes/decisoes/index.mdx',
    `${cabecalho({ title: 'Decisões (ADRs)', description: 'Cada decisão de arquitetura vira um registro curto, com contexto, decisão, status e consequências.' })}Uma ADR (registro de decisão de arquitetura) guarda uma decisão e o motivo dela. Cada arquivo tem um único status:\n\n- **Aceito**: decisão do dono do produto.\n- **Aceito (delegado)**: decisão tomada pelo coordenador por delegação expressa do dono, que pode revê-la a qualquer momento.\n- **Proposto**: recomendação que ainda depende de confirmação ou de medição. Aparece como proposta no título.\n- **Substituído**: trocada por outra ADR, citada no status.\n\nTotal: ${adrs.length} ADRs neste site (${adrs.filter((a) => a.classe === 'proposto').length} propostas).\n\n${blocosAdr}`
  );

  // página do estado (tabelas por domínio)
  const rotuloNivel = (n) => NIVEIS[n];
  const blocosEstado = DOMINIOS.map((d) => {
    const linhas = roadmapSpecs.filter((r) => r.dominio === d.id);
    const tabela = ['| Spec | Nível de prova | Evidência e limites (ROADMAP) |', '|---|---|---|', ...linhas.map((r) => `| [${r.id}](${r.rota}) | **${rotuloNivel(r.nivel)}** | ${mdxSeguro(r.estado)} |`)].join('\n');
    return `## ${d.titulo}\n\n${tabela}\n`;
  }).join('\n');
  const contagem = Object.fromEntries(Object.keys(NIVEIS).map((n) => [n, roadmapSpecs.filter((r) => r.nivel === n).length]));
  const dataTxt = roadmap.data ? `Data do ROADMAP: ${roadmap.data} (último commit do arquivo).` : 'Data do ROADMAP: sem histórico git disponível nesta cópia.';
  const resumoBloco = `${dataTxt}\n\nResumo geral do ROADMAP, que inclui as specs da Estação Beta ${mdxSeguro(preparaMarkdown(roadmap.resumo.replace(/^Resumo /, ''), 'docs/specs/ROADMAP.md'))}\n\nNos quatro domínios do Alicerce: ${roadmapSpecs.length} specs, das quais ${contagem.conteiner} provadas em contêiner, ${contagem.documento} só documento, ${contagem.bloqueado} bloqueadas e ${contagem['maquina-real']} provadas em máquina real.`;

  // portes (do plano dos serviços de base)
  const planoBase = existe('docs/specs/servidores/servicos-de-base/plan.md') ? ler('docs/specs/servidores/servicos-de-base/plan.md') : '';
  const portes = [...planoBase.matchAll(/^- \*\*Porte ([PMG])\*\* (.+)$/gm)].map((m) => ({ id: m[1], texto: m[2] }));
  const blocoPortes = portes.map((p) => `- **Porte ${p.id}** ${mdxSeguro(preparaMarkdown(p.texto, 'docs/specs/servidores/servicos-de-base/plan.md'))}`).join('\n');

  // listas dos índices de domínio
  const listaSpecs = (d) =>
    specs
      .filter((s) => s.dominio === d)
      .map((s) => {
        const nv = nivelPorId.get(s.id);
        const desc = resumo(s.corpo.replace(/^## .*\n/gm, ''), 200);
        return `- [${mdxSeguro(s.titulo)}](${s.rota}) (\`${s.id}\`). **${nv ? rotuloNivel(nv.nivel) : 'Sem linha no ROADMAP'}.** ${mdxSeguro(desc)}`;
      })
      .join('\n');
  const listaEstudos = (d) => estudos.filter((e) => e.dominio === d).map((e) => `- [${mdxSeguro(e.titulo)}](${e.rota})`).join('\n');
  const listaAdrs = (d) => adrs.filter((a) => a.dominio === d).map((a) => `- [${mdxSeguro(a.titulo)}](${a.rota}). ${a.classe === 'proposto' ? '**Proposta**: ' : ''}${mdxSeguro(a.status)}.`).join('\n');

  // versão e novidades da versão
  const versao = lerVersao();
  const relNovidades = `docs/RELEASE-${versao}.md`;
  let novidades = '';
  if (existe(relNovidades)) {
    const { corpo } = separaTitulo(ler(relNovidades));
    const linhasNov = preparaMarkdown(corpo, relNovidades, { mdx: true }).split('\n');
    // Só o primeiro bloco (parágrafo e lista de pontos): o texto completo fica em docs/RELEASE-<versão>.md.
    const corte = [];
    let viuLista = false;
    for (const l of linhasNov) {
      const ehItem = /^\s*[-*] /.test(l);
      if (viuLista && l.trim() && !ehItem) break;
      if (/^#{1,6} /.test(l) && corte.some((x) => x.trim())) break;
      if (ehItem) viuLista = true;
      corte.push(/^#{2,5} /.test(l) ? l.replace(/^(#{2,5}) /, (_, h) => `${h}# `) : l);
    }
    novidades = `## Novidades da ${versao}\n\n${corte.join('\n').trim()}\n`;
  }
  writeFileSync(VERSAO_JSON, `${JSON.stringify({ versao, novidades: Boolean(novidades) }, null, 2)}\n`);

  // resumo por frente (para a página Estado de produto): contagem por nível, sem tabela de specs
  const resumoFrentes = DOMINIOS.map((d) => {
    const l = roadmapSpecs.filter((r) => r.dominio === d.id);
    const c = (n) => l.filter((r) => r.nivel === n).length;
    const partes = [`${c('conteiner')} provadas em contêiner`, `${c('documento')} só em documento`];
    if (c('bloqueado')) partes.push(`${c('bloqueado')} bloqueadas`);
    partes.push(`${c('maquina-real')} em máquina real`);
    return `- **${d.titulo}**: ${l.length} specs, ${partes.join(', ')}.`;
  }).join('\n');

  const textoNiveis = Object.entries(NIVEIS)
    .filter(([n]) => n !== 'outro')
    .map(([n, r]) => `- **${r}**: ${{ documento: 'só spec, plano e tarefas, sem código nem medição.', conteiner: 'há código ou medição que rodou em contêiner (Docker Desktop em Mac, arm64) ou em testes locais sem rede. Não prova hardware x86 nem Windows.', 'maquina-real': 'rodou em máquina física, com hardware e sistema reais. Hoje nenhuma spec está neste nível.', bloqueado: 'o avanço depende de algo externo, que o ROADMAP explica.' }[n]}`)
    .join('\n');

  const simples = {
    VERSAO: versao,
    DATA_ROADMAP: roadmap.data || 'data indisponível nesta cópia',
    N_SPECS: String(roadmapSpecs.length),
    N_CONTEINER: String(contagem.conteiner),
    N_DOCUMENTO: String(contagem.documento),
    N_BLOQUEADO: String(contagem.bloqueado),
    N_MAQUINA_REAL: String(contagem['maquina-real']),
    N_ADRS: String(adrs.length),
    N_PROPOSTAS: String(adrs.filter((a) => a.classe === 'proposto').length),
    N_ESTUDOS: String(estudos.length)
  };
  const blocos = { ESTADO: blocosEstado, RESUMO: resumoBloco, PORTES: blocoPortes, NIVEIS: textoNiveis, FRENTES: resumoFrentes, NOVIDADES: novidades };

  const marcadores = (texto, dominio) =>
    texto.replace(/\{\/\* SYNC:([A-Z_]+) \*\/\}/g, (todo, nome) => {
      if (nome === 'SPECS') return dominio ? listaSpecs(dominio) : '';
      if (nome === 'ESTUDOS') return dominio ? listaEstudos(dominio) : '';
      if (nome === 'ADRS') return dominio ? listaAdrs(dominio) : '';
      if (nome in simples) return simples[nome];
      if (nome in blocos) return blocos[nome];
      return todo;
    });

  for (const raiz of [SAIDA, SAIDA_PRODUTO]) {
    for (const arq of listaMdx(raiz)) {
      const relSaida = relative(raiz, arq).split('\\').join('/');
      const dominio = raiz === SAIDA ? IDS_DOMINIO.find((d) => relSaida === `${d}/index.mdx`) : undefined;
      const antes = readFileSync(arq, 'utf8');
      const depois = marcadores(antes, dominio);
      if (depois !== antes) writeFileSync(arq, depois);
    }
  }

  // rodapé de dados
  const dados = {
    esquema: 1,
    versao,
    github: GITHUB,
    roadmap: { fonte: 'docs/specs/ROADMAP.md', data: roadmap.data, resumo: roadmap.resumo, specs: roadmapSpecs, contagem },
    niveis: NIVEIS,
    portes,
    dominios: DOMINIOS.map((d) => ({ ...d, specs: specs.filter((s) => s.dominio === d.id).length })),
    specs: specs.map((s) => ({ id: s.id, dominio: s.dominio, feature: s.feature, titulo: s.titulo, rota: s.rota, ...(nivelPorId.get(s.id) ?? { nivel: null, estado: null }) })),
    adrs: adrs.map((a) => ({ dominio: a.dominio, slug: a.slug, titulo: a.titulo, data: a.data, status: a.status, classe: a.classe, rota: a.rota })),
    estudos: estudos.map((e) => ({ dominio: e.dominio, titulo: e.titulo, fonte: e.rel, rota: e.rota })),
    paginas
  };
  writeFileSync(DADOS, `${JSON.stringify(dados, null, 2)}\n`);
  // imagens presentes em public/img: o componente Imagem usa o fallback da marca para as que ainda não chegaram
  const imagens = existsSync(PUBLIC_IMG) ? readdirSync(PUBLIC_IMG).filter((f) => /\.(webp|png)$/.test(f)).sort() : [];
  writeFileSync(IMAGENS_JSON, `${JSON.stringify(imagens, null, 2)}\n`);
  return dados;
}

if (process.argv[1] && resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  const d = sincroniza();
  console.log(`sync: ${d.specs.length} specs, ${d.adrs.length} ADRs, ${d.estudos.length} estudos, ${Object.keys(d.paginas).length} páginas geradas`);
}
