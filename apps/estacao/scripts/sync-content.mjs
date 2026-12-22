#!/usr/bin/env node
// Gera content/docs/** e lib/dados.json a partir do próprio repositório (fonte única).
// Lê docs/specs, docs/adr, ROADMAP, READMEs e ESTUDOs; nada do que sai daqui é escrito à mão.
// As poucas páginas escritas à mão ficam em conteudo-manual/ e só recebem marcadores (@@...@@).
// Sem dependências: só Node. Caminhos sempre relativos à raiz do repositório.
import { execFileSync } from 'node:child_process';
import { existsSync, mkdirSync, readFileSync, readdirSync, rmSync, statSync, writeFileSync } from 'node:fs';
import { dirname, join, posix, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const AQUI = dirname(fileURLToPath(import.meta.url));
const APP = resolve(AQUI, '..');
const RAIZ_PADRAO = resolve(APP, '..', '..');
export const GITHUB = 'https://github.com/fundacaobeta/distro-estacao-beta';
const RAMO = 'main';

// ---------------------------------------------------------------- configuração

/** Páginas de produto escritas à mão (conteudo-manual/produto/<nome>.mdx), na ordem do menu. */
export const PRODUTO = ['produto', 'como-funciona', 'edicoes', 'seguranca', 'testar', 'estado', 'faq', 'participar'];
/** Versão usada quando o arquivo VERSION da raiz do repositório ainda não existe. */
export const VERSAO_PADRAO = '0.1.0';

const DOMINIOS_ADR = ['estacao', 'aplicativos', 'hardware', 'laboratorio', 'produto'];
// ADRs de modelo comercial ficam fora: o site não promete preço nem economia.
const ADRS_FORA = new Set(['produto/modelo-comercial-aberto-20-por-cento']);

/** Seções do site. `specs` são ids de docs/specs/<id>; `docs` são arquivos do repositório. */
export const SECOES = [
  {
    slug: 'edicoes', titulo: 'Edições', icon: 'Layers',
    resumo: 'As edições da Estação (Lite, Comum, Escolar e Workstation), o piso de hardware de cada uma e o ambiente gráfico.',
    specs: ['estacao/edicoes-e-ambiente-grafico', 'estacao/edicao-workstation'],
    adrs: ['estacao/edicoes-lite-comum-escolar', 'estacao/quarta-edicao-workstation', 'estacao/edicao-workstation', 'estacao/workstation-excecoes-as-travas', 'estacao/workstation-driver-nvidia', 'estacao/duas-edicoes-lite-e-comum', 'estacao/visual-inspirado-no-zorin'],
    docs: [
      { fonte: 'estacao/imagens/README.md', slug: 'imagens' },
      { fonte: 'estacao/imagens/RESULTADOS.md', slug: 'imagens-resultados' },
      { fonte: 'estacao/imagens/workstation/README.md', slug: 'workstation-imagem' },
      { fonte: 'estacao/imagens/workstation/ESTUDO.md', slug: 'workstation-estudo' }
    ]
  },
  {
    slug: 'instalado', titulo: 'O que vem instalado', icon: 'PackageCheck',
    resumo: 'O navegador Chromium gerenciado, o escritório ArtCraft, as fontes livres e a regra de que o usuário não instala programas sem a TI.',
    specs: ['estacao/navegador-gerenciado', 'aplicativos/beta-apps-artcraft'],
    adrs: ['estacao/chromium-navegador-padrao', 'estacao/navegador-personalizado-sem-fork', 'aplicativos/escritorio-somente-artcraft', 'estacao/nenhuma-instalacao-sem-ti', 'estacao/fontes-metricas-livres', 'produto/contribuicao-upstream-artcraft', 'estacao/kerberos-spn-sem-cname'],
    docs: [{ fonte: 'estacao/pacotes/fontes/README.md', slug: 'fontes-metricas' }]
  },
  {
    slug: 'seguranca', titulo: 'Segurança e travas', icon: 'ShieldCheck',
    resumo: 'As travas da estação (o que o usuário comum não consegue mudar), as políticas por perfil, certificados e o que cada medição provou.',
    specs: ['estacao/travas-shadow-ti', 'estacao/politicas-da-estacao', 'aplicativos/certificados-e-assinatura'],
    adrs: ['estacao/travas-userns-noexec-run-user-e-doh', 'estacao/usb-armazenamento-somente-leitura', 'aplicativos/confianca-icp-brasil-por-finalidade', 'estacao/nenhuma-instalacao-sem-ti'],
    docs: [
      { fonte: 'estacao/politicas/README.md', slug: 'politicas' },
      { fonte: 'estacao/politicas/desktop/sessao-descartavel/README.md', slug: 'sessao-descartavel' },
      { fonte: 'estacao/politicas/desktop/sessao-descartavel/ESTUDO.md', slug: 'sessao-descartavel-estudo' },
      { fonte: 'estacao/politicas/eventos/README.md', slug: 'eventos' },
      { fonte: 'estacao/politicas/eventos/ESTUDO.md', slug: 'eventos-estudo' },
      { fonte: 'estacao/politicas/rede/README.md', slug: 'rede' },
      { fonte: 'estacao/politicas/rede/ESTUDO.md', slug: 'rede-estudo' },
      { fonte: 'estacao/politicas/certificados/README.md', slug: 'certificados' },
      { fonte: 'estacao/politicas/certificados/ESTUDO.md', slug: 'certificados-estudo' }
    ]
  },
  {
    slug: 'instalador', titulo: 'Instalador por perfil de uso', icon: 'HardDriveDownload',
    resumo: 'Como a máquina é instalada: o instalador pergunta o uso e aplica o perfil. Inclui a base da distro e a imagem imutável.',
    specs: ['estacao/instalador-e-provisionamento', 'estacao/base-e-build'],
    adrs: ['estacao/instalador-pergunta-o-uso', 'estacao/imutavel-preferido', 'estacao/base-da-distro'],
    docs: [
      { fonte: 'estacao/instalador/README.md', slug: 'instalador', grupo: 'guias' },
      { fonte: 'estacao/instalador/ESTUDO.md', slug: 'instalador-estudo' },
      { fonte: 'estacao/instalador/firstboot/README.md', slug: 'primeiro-boot', grupo: 'guias' }
    ]
  },
  {
    slug: 'windows', titulo: 'Convivência com Windows', icon: 'MonitorCog',
    resumo: 'O kit de instalação e de políticas de grupo para as máquinas que continuam em Windows, e a compatibilidade com aplicativos Windows.',
    specs: ['estacao/kit-windows', 'aplicativos/compatibilidade-windows'],
    adrs: ['estacao/kit-windows-convivencia', 'estacao/kit-windows-niveis-por-versao', 'estacao/windows-7-e-xp-sem-agente', 'estacao/prazo-de-saida-do-windows-10', 'aplicativos/compatibilidade-windows-wine'],
    docs: [{ fonte: 'estacao/windows/README.md', slug: 'kit-windows', grupo: 'guias' }]
  },
  {
    slug: 'pendrive', titulo: 'Pendrive de teste e bancada x86', icon: 'Usb',
    resumo: 'O pendrive que permite testar a Estação em uma máquina x86-64 sem alterar os discos, e os guias públicos de quem testa.',
    specs: ['laboratorio/pendrives-de-teste', 'laboratorio/bancada-x86'],
    adrs: ['laboratorio/pendrives-de-teste-bootaveis', 'laboratorio/pendrive-manifesto-v2'],
    docs: [
      { fonte: 'lab/pendrive/GUIA-DANILO.md', slug: 'guia-de-teste-com-pendrive', titulo: 'Guia de teste com o pendrive da bancada', guia: 'pendrive', grupo: 'comecar' },
      { fonte: 'lab/bancada-x86/GUIA-DANILO-8GB.md', slug: 'guia-de-instalacao-pendrive-8gb', titulo: 'Guia de instalação e teste com pendrive de 8 GB', guia: 'instalacao', grupo: 'comecar' },
      { fonte: 'lab/pendrive/README.md', slug: 'pendrive', grupo: 'guias' },
      { fonte: 'lab/pendrive/ESTUDO.md', slug: 'pendrive-estudo' },
      { fonte: 'lab/pendrive/RESULTADOS-DO-MAC.md', slug: 'pendrive-resultados' },
      { fonte: 'lab/bancada-x86/README.md', slug: 'bancada', grupo: 'guias' },
      { fonte: 'lab/bancada-x86/ESTUDO.md', slug: 'bancada-estudo' },
      { fonte: 'lab/bancada-x86/RESULTADOS-DO-MAC.md', slug: 'bancada-resultados' },
      { fonte: 'lab/bancada-x86/instalar-debian/README.md', slug: 'instalar-debian', grupo: 'guias' }
    ]
  },
  {
    slug: 'hardware', titulo: 'Hardware e obsolescência', icon: 'Cpu',
    resumo: 'Como classificar a vida útil das máquinas, o inventário de hardware e a pesquisa de compras públicas.',
    specs: ['hardware/hardware-e-obsolescencia'],
    adrs: [],
    docs: [
      { fonte: 'ferramentas/inventario/README.md', slug: 'inventario' },
      { fonte: 'ferramentas/inventario/capturar-hardware/README.md', slug: 'capturar-hardware' },
      { fonte: 'ferramentas/inventario/capturar-hardware/ESTUDO.md', slug: 'capturar-hardware-estudo' },
      { fonte: 'pesquisa/compras/README.md', slug: 'pesquisa-de-compras' }
    ]
  }
];

/** Grupos da documentação (/docs), organizados por tarefa e público, não por tipo de arquivo. */
export const GRUPOS = [
  { slug: 'comecar', titulo: 'Começar', icon: 'Rocket', resumo: 'O caminho mais curto para testar a Estação: os guias do pendrive e a explicação de por que ainda não há imagem para baixar.' },
  { slug: 'guias', titulo: 'Guias', icon: 'BookOpenCheck', resumo: 'Passo a passo para instalar, configurar perfis, usar o kit Windows, montar o pendrive e contribuir.' },
  { slug: 'conceitos', titulo: 'Conceitos', icon: 'Lightbulb', resumo: 'Como cada parte funciona, por assunto: edições, o que vem instalado, segurança, instalador, Windows, pendrive e hardware.' },
  { slug: 'referencia', titulo: 'Referência', icon: 'Library', resumo: 'Módulos, contratos entre módulos, políticas e o estado de cada especificação (ROADMAP).' },
  { slug: 'decisoes', titulo: 'Decisões e especificações', icon: 'Scale', resumo: 'As decisões registradas (ADRs) com o status de cada uma e as especificações, agrupadas por assunto.' },
  { slug: 'estudos', titulo: 'Estudos e medições', icon: 'FlaskConical', resumo: 'Estudos, medições e resultados de laboratório, com o que foi e o que não foi verificado.' }
];

/** Grupo de um documento do repositório: guias e estudos por tipo de uso; o resto é referência. */
export function grupoDoc(d) {
  if (d.grupo) return d.grupo;
  if (d.guia) return 'guias';
  if (/(^|\/)(ESTUDO|RESULTADOS[^/]*)\.md$/.test(d.fonte)) return 'estudos';
  return 'referencia';
}

/** Onde cada página escrita à mão vai parar dentro de /docs. As demais (por assunto) viram conceitos. */
const DESTINO_MANUAL = {
  index: 'index.mdx',
  decisoes: 'decisoes/index.mdx',
  'estado-do-projeto': 'referencia/estado-do-projeto.mdx',
  baixar: 'comecar/baixar.mdx',
  contribuir: 'guias/contribuir.mdx'
};
const urlDeDestino = (rel) => {
  const u = '/docs/' + rel.replace(/\.mdx?$/, '').replace(/(^|\/)index$/, '');
  return u.replace(/\/$/, '');
};

/** Páginas escritas à mão (conteudo-manual/<nome>.mdx), na ordem do menu. `secao` casa com SECOES. */
const MANUAIS_RAIZ = ['index', 'edicoes', 'instalado', 'seguranca', 'instalador', 'windows', 'pendrive', 'hardware', 'estado-do-projeto', 'decisoes', 'baixar', 'contribuir'];

// Substituições de privacidade/neutralidade aplicadas a todo texto gerado.
// O guia público não leva nome de pessoa nem o número da issue de uma máquina específica.
const NOMES_GERAIS = [
  [/(?:lab\/bancada-x86\/)?GUIA-DANILO-8GB\.md/g, 'guia de instalação com pendrive de 8 GB'],
  [/(?:lab\/pendrive\/)?GUIA-DANILO\.md/g, 'guia de teste com o pendrive'],
  [/do próprio Danilo/g, 'da própria pessoa que usa a máquina'],
  [/\b(d)o Danilo\b/gi, '$1e quem testa'],
  [/\b(a)o Danilo\b/gi, '$1 quem testa'],
  [/\b(o) Danilo\b/g, 'quem testa'],
  [/\bO Danilo\b/g, 'Quem testa'],
  [/\bDanilo\b/g, 'quem testa']
];

// Regras só dos dois guias. Cada regra precisa casar; se a fonte mudar, o sync falha em vez de publicar texto errado.
const REGRAS_GUIA = {
  pendrive: [
    [/issue #67 do repositório `fundacaobeta\/distro-estacao-beta` \(se for público\)/, 'issue de acompanhamento do teste, no repositório `fundacaobeta/distro-estacao-beta`']
  ],
  instalacao: [
    [
      /Este guia é para a máquina descrita na #68:\n(?:- .*\n)+/,
      'Este guia é para quem vai testar a Estação Beta em um notebook ou desktop x86-64 com UEFI. Os exemplos usam uma máquina de referência: notebook com 8 GB de RAM, UEFI com Secure Boot desligado, SSD NVMe de 256 GB e HD de 1 TB, os dois em modo **RAID** (Intel RST). Troque os tamanhos e nomes de disco pelos da sua máquina.\n'
    ],
    [/\(Insyde\)/, ''],
    [/algumas BIOS Insyde da Acer escondem/, 'algumas BIOS escondem']
  ]
};

// Referências a issue de máquina específica: texto neutro.
const ISSUE_MAQUINA = [[/#68\b/g, 'issue de acompanhamento do teste']];

// ---------------------------------------------------------------- utilidades

export function lerTexto(p) {
  return readFileSync(p, 'utf8').replace(/\r\n/g, '\n');
}

/** Remove nome de pessoa do texto publicado. Roda sobre tudo o que o sync escreve, depois de resolvidos os links. */
export function anonimizar(texto) {
  let t = texto;
  for (const [re, sub] of NOMES_GERAIS) t = t.replace(re, sub);
  return t;
}

function escreve(p, texto) {
  mkdirSync(dirname(p), { recursive: true });
  writeFileSync(p, anonimizar(texto));
}

export function semMarcacao(s) {
  return s
    .replace(/!\[[^\]]*\]\([^)]*\)/g, '')
    .replace(/\[([^\]]*)\]\([^)]*\)/g, '$1')
    .replace(/[`*_]/g, '')
    .replace(/<[^>]+>/g, '')
    .replace(/\s+/g, ' ')
    .trim();
}

function resumir(s, max = 200) {
  const t = semMarcacao(s);
  if (t.length <= max) return t;
  const corte = t.slice(0, max);
  const ultimo = Math.max(corte.lastIndexOf('. '), corte.lastIndexOf('; '));
  return (ultimo > 80 ? corte.slice(0, ultimo + 1) : corte.replace(/\s+\S*$/, '') + '…').trim();
}

function yaml(s) {
  return JSON.stringify(s);
}

function frontmatter(titulo, descricao) {
  return `---\ntitle: ${yaml(titulo)}\ndescription: ${yaml(descricao ?? '')}\n---\n\n`;
}

function primeiroParagrafo(corpo) {
  const linhas = corpo.split('\n');
  let atual = [];
  let fence = false;
  for (const l of linhas) {
    if (/^```/.test(l)) { fence = !fence; continue; }
    if (fence) continue;
    if (/^\s*$/.test(l)) { if (atual.length) break; continue; }
    if (/^(#|\||>|- |\* |\d+\. |---)/.test(l)) { if (atual.length) break; continue; }
    atual.push(l);
  }
  return atual.join(' ');
}

function secao(corpo, nome) {
  const m = corpo.match(new RegExp(`^## ${nome}\\s*\\n([\\s\\S]*?)(?=^## |$(?![\\s\\S]))`, 'm'));
  return m ? m[1].trim() : '';
}

// ---------------------------------------------------------------- leitura do repositório

function dataDoRoadmap(raiz) {
  try {
    const d = execFileSync('git', ['-C', raiz, 'log', '-1', '--format=%cs', '--', 'docs/specs/ROADMAP.md'], { encoding: 'utf8', stdio: ['ignore', 'pipe', 'ignore'] }).trim();
    if (/^\d{4}-\d{2}-\d{2}$/.test(d)) return d;
  } catch { /* sem git: cai no padrão */ }
  return null;
}

export const NIVEIS = {
  documento: { rotulo: 'Só documento', curto: 'só documento' },
  desenho: { rotulo: 'Desenho com teste estático', curto: 'desenho e teste estático' },
  conteiner: { rotulo: 'Protótipo provado em contêiner', curto: 'provado em contêiner' },
  real: { rotulo: 'Provado em máquina real', curto: 'provado em máquina real' },
  bloqueado: { rotulo: 'Bloqueado', curto: 'bloqueado' },
  outro: { rotulo: 'Estado não classificado', curto: 'não classificado' }
};

export function nivelDe(estado) {
  const e = estado.trim().toLowerCase();
  if (e.startsWith('bloqueado')) return 'bloqueado';
  if (e.startsWith('só documento')) return 'documento';
  if (e.startsWith('protótipo provado em contêiner')) return 'conteiner';
  if (e.startsWith('provado em máquina real')) return 'real';
  if (e.startsWith('desenho')) return 'desenho';
  return 'outro';
}

export function lerRoadmap(raiz) {
  const texto = lerTexto(join(raiz, 'docs/specs/ROADMAP.md'));
  const specs = {};
  let onda = '';
  for (const l of texto.split('\n')) {
    const h = l.match(/^## (Onda \d+: .*)$/);
    if (h) { onda = h[1]; continue; }
    const m = l.match(/^\| \[([a-z0-9-]+\/[a-z0-9-]+)\]\([^)]*\) \| (.*?) \| (.*) \|$/);
    if (m && onda) {
      const estado = m[3].trim();
      const ev = estado.match(/Evidência:\s*(.*)$/);
      specs[m[1]] = { id: m[1], onda, depende: m[2].trim(), estado, nivel: nivelDe(estado), evidencia: ev ? ev[1].trim() : '' };
    }
  }
  const semLinks = (t) => t.replace(/\[([^\]]*)\]\([^)]*\)/g, '$1');
  const resumo = semLinks((texto.match(/^Resumo \(.*$/m) ?? [''])[0]);
  const legenda = semLinks((texto.match(/^## Estado\n[\s\S]*?(?=^Resumo \()/m) ?? [''])[0].replace(/^## Estado\n/, '').trim());
  return { specs, resumo, legenda };
}

export function lerAdrs(raiz) {
  const adrs = [];
  for (const dom of DOMINIOS_ADR) {
    const dir = join(raiz, 'docs/adr', dom);
    if (!existsSync(dir)) continue;
    for (const arq of readdirSync(dir).filter((f) => f.endsWith('.md')).sort()) {
      const nome = arq.replace(/\.md$/, '');
      const id = `${dom}/${nome}`;
      if (ADRS_FORA.has(id)) continue;
      const texto = lerTexto(join(dir, arq));
      const titulo = (texto.match(/^# (.+)$/m) ?? [, nome])[1].trim();
      const statusLinha = (texto.match(/^- \*\*Status:\*\*\s*(.+)$/m) ?? [, ''])[1].trim();
      const data = (texto.match(/^- \*\*Data:\*\*\s*(.+)$/m) ?? [, ''])[1].trim();
      const classe = /^Proposto/i.test(statusLinha) ? 'proposto'
        : /^Aceito \(delegado\)/i.test(statusLinha) ? 'aceito-delegado'
        : /^Aceito/i.test(statusLinha) ? 'aceito'
        : /^Substituíd/i.test(statusLinha) ? 'substituido'
        : /^Rejeitad/i.test(statusLinha) ? 'rejeitado' : 'outro';
      adrs.push({ id, dominio: dom, nome, titulo, data, status: statusLinha, classe, fonte: `docs/adr/${dom}/${arq}`, pagina: `/docs/decisoes/adr/${dom}/${nome}`, paginaAntiga: `/tecnico/decisoes/${dom}/${nome}`, texto });
    }
  }
  return adrs;
}

export const ROTULO_STATUS = {
  aceito: 'Aceito',
  'aceito-delegado': 'Aceito (delegado)',
  proposto: 'Proposto',
  substituido: 'Substituído',
  rejeitado: 'Rejeitado',
  outro: 'Sem classificação'
};

// ---------------------------------------------------------------- conversão de markdown

function urlGithub(raiz, caminho) {
  const abs = join(raiz, caminho);
  const tipo = existsSync(abs) && statSync(abs).isDirectory() ? 'tree' : 'blob';
  return `${GITHUB}/${tipo}/${RAMO}/${caminho.replace(/\/$/, '')}`;
}

/** Converte um markdown do repositório em markdown seguro para o site. */
export function converter(corpo, ctx) {
  const { fonte, mapa, refs, aviso, pagina } = ctx;
  let t = corpo.replace(/<!--[\s\S]*?-->/g, '');
  if (ctx.guia) {
    for (const [re, sub] of REGRAS_GUIA[ctx.guia]) {
      if (!re.test(t)) throw new Error(`sync: regra do guia '${ctx.guia}' não casou em ${fonte}: ${re}`);
      t = t.replace(re, sub);
    }
  }
  for (const [re, sub] of ISSUE_MAQUINA) if (ctx.guia) t = t.replace(re, sub);

  const saida = [];
  let fence = false;
  for (const linha of t.split('\n')) {
    if (/^\s*(```|~~~)/.test(linha)) { fence = !fence; saida.push(linha); continue; }
    if (fence) { saida.push(linha); continue; }
    // 1) links markdown na linha inteira (o texto do link pode ter código), fora de trechos de código
    const spans = [...linha.matchAll(/`+[^`]*`+/g)].map((m) => [m.index, m.index + m[0].length]);
    const dentro = (i) => spans.some(([x, y]) => i >= x && i < y);
    const comLinks = linha.replace(/(!?)\[((?:[^\]\\]|\\.)*)\]\(([^)\s]+)(?:\s+"[^"]*")?\)/g, (todo, img, texto, alvo, pos) => {
      if (dentro(pos)) return todo;
      if (img) return texto;
      const novo = reescreverLink(alvo, ctx);
      return novo === null ? texto : `[${texto}](${novo})`;
    });
    // 2) separa trechos de código em linha (ímpares) do texto (pares)
    const partes = comLinks.split(/(`+[^`]*`+)/);
    for (let i = 0; i < partes.length; i++) {
      let p = partes[i];
      if (i % 2 === 1) {
        // `docs/adr/x/y.md` ou `dominio/nome` sem ambiguidade viram link, a não ser que já estejam num texto de link
        const emLink = (partes[i - 1] ?? '').endsWith('[') && (partes[i + 1] ?? '').startsWith('](');
        const miolo = p.replace(/^`+|`+$/g, '');
        let alvo = mapa.get(miolo);
        if (!alvo && refs.get(miolo)?.length === 1) alvo = refs.get(miolo)[0];
        if (!emLink && alvo && alvo !== pagina) p = `[${p}](${alvo})`;
        partes[i] = p;
        continue;
      }
      // autolinks <https://...> viram links; outros "<" viram texto
      p = p.replace(/<((?:https?|mailto):[^>\s]+)>/g, '[$1]($1)');
      p = p.replace(/<(?=[A-Za-z/!])/g, '&lt;');
      partes[i] = p;
    }
    saida.push(partes.join(''));
  }
  void aviso;
  return saida.join('\n');
}

function reescreverLink(alvo, ctx) {
  const { raiz, fonte, mapa, aviso } = ctx;
  if (/^(https?:|mailto:)/.test(alvo)) return alvo;
  if (alvo.startsWith('#')) return alvo;
  const [caminhoBruto, ancora = ''] = alvo.split(/(?=#)/);
  const caminho = posix.normalize(posix.join(posix.dirname(fonte), decodeURI(caminhoBruto)));
  if (caminho.startsWith('..')) { aviso(`${fonte}: link fora do repositório: ${alvo}`); return null; }
  const semBarra = caminho.replace(/\/$/, '');
  if (mapa.has(semBarra)) return mapa.get(semBarra) + ancora;
  if (existsSync(join(raiz, semBarra))) return urlGithub(raiz, semBarra) + ancora;
  aviso(`${fonte}: link sem destino: ${alvo}`);
  return null;
}

// ---------------------------------------------------------------- geração

function bannerNivel(spec, dataRoadmap, nenhumReal) {
  const nivel = NIVEIS[spec.nivel];
  const data = dataRoadmap ? ` (ROADMAP de ${dataRoadmap})` : '';
  const aviso = nenhumReal ? ' Nenhum resultado do repositório vem de máquina real.' : '';
  return `> **Nível de prova${data}: ${nivel.rotulo}.**${aviso} Estado no ROADMAP: ${spec.estado.replace(/\s+$/, '')}${/[.!?]$/.test(spec.estado) ? '' : '.'}\n\n`;
}

function bannerAdr(adr) {
  let nota = '';
  if (adr.classe === 'proposto') nota = ' **Proposta:** ainda não é decisão. Depende de confirmação ou de medição.';
  else if (adr.classe === 'aceito-delegado') nota = ' Decisão tomada pelo coordenador por delegação expressa do dono, revisável por ele a qualquer momento.';
  else if (adr.classe === 'aceito') nota = ' Decisão do dono do produto.';
  else if (adr.classe === 'substituido') nota = ' Decisão substituída por outra; vale só como histórico.';
  return `> **Status:** ${adr.status.replace(/\.$/, '')}.${nota}\n\n`;
}

function linkFonte(caminho) {
  // Arquivo com nome de pessoa no nome: o link aponta para a pasta, para o nome não ir ao site.
  if (/danilo/i.test(caminho)) return linkFonte(posix.dirname(caminho) + '/').replace(/\/blob\//, '/tree/');
  return `[${caminho}](${GITHUB}/blob/${RAMO}/${caminho})`;
}

function tirarH1(corpo) {
  const m = corpo.match(/^# (.+)\n+/);
  return m ? { titulo: m[1].trim(), resto: corpo.slice(m[0].length) } : { titulo: null, resto: corpo };
}

const QUEBRA = '\u0001BR\u0001';

/** Escapa o que o MDX leria como código (chaves e "<") fora de trechos entre crases. */
export function escMdx(texto) {
  return String(texto)
    .split(/(`+[^`]*`+)/)
    .map((p, i) => (i % 2 === 1 ? p : p.replace(/\{/g, '\\{').replace(/\}/g, '\\}').replace(/<(?=[A-Za-z/!])/g, '&lt;')))
    .join('');
}

function linhaTabela(...cols) {
  const c = cols.map((x) => escMdx(String(x).replace(/\|/g, '\\|').replace(/\n/g, ' ')).split(QUEBRA).join('<br />'));
  return `| ${c.join(' | ')} |`;
}

/** Versão do produto: arquivo VERSION da raiz do repositório, ou VERSAO_PADRAO se ele não existir. */
export function lerVersao(raiz) {
  const p = join(raiz, 'VERSION');
  if (!existsSync(p)) return { versao: VERSAO_PADRAO, doArquivo: false };
  const v = lerTexto(p).trim();
  if (!/^\d+\.\d+\.\d+(?:[-+][0-9A-Za-z.-]+)?$/.test(v)) throw new Error(`sync: VERSION inválido: ${JSON.stringify(v)}`);
  return { versao: v, doArquivo: true };
}

/**
 * Notas da versão (docs/RELEASE-<versao>.md), reduzidas a títulos, parágrafos e listas, para caber numa seção curta.
 * Sem o arquivo, devolve null e o site diz isso sem alarde.
 */
export function lerNovidades(raiz, versao, ctxBase) {
  const fonte = `docs/RELEASE-${versao}.md`;
  const p = join(raiz, fonte);
  if (!existsSync(p)) return null;
  const { resto } = tirarH1(lerTexto(p));
  const corpo = converter(resto, { ...ctxBase, fonte, pagina: '/estado' });
  // Só o primeiro bloco do documento (antes do segundo título): o primeiro parágrafo e os itens de lista.
  // O resto das notas é técnico e fica no arquivo, com link.
  const saida = [];
  let fence = false;
  let vistoTitulo = false;
  let paragrafos = 0;
  let emParagrafo = false;
  for (const l of corpo.split('\n')) {
    if (/^\s*(```|~~~)/.test(l)) { fence = !fence; continue; }
    if (fence) continue;
    if (/^#{1,6}\s/.test(l)) { if (vistoTitulo || saida.length) break; vistoTitulo = true; continue; }
    if (/^\s*$/.test(l)) { emParagrafo = false; if (saida.length && saida.at(-1) !== '') saida.push(''); continue; }
    if (/^\s*[-*] /.test(l)) { saida.push(l); continue; }
    if (!emParagrafo) { paragrafos++; emParagrafo = true; }
    if (paragrafos === 1) saida.push(l);
  }
  const texto = escMdx(saida.join('\n').replace(/\n{3,}/g, '\n\n').trim());
  return { fonte, texto };
}

export function gerar({ raiz = RAIZ_PADRAO, saida = join(APP, 'content/docs'), dados = join(APP, 'lib/dados.json'), manual = join(APP, 'conteudo-manual'), saidaProduto = join(dirname(saida), 'produto'), versaoJson = join(dirname(dados), 'versao.json'), redirecionamentos = join(dirname(dados), 'redirecionamentos.json'), imagensJson = join(dirname(dados), 'imagens.json'), publicImg = join(APP, 'public', 'img') } = {}) {
  const avisos = [];
  const aviso = (m) => avisos.push(m);
  const roadmap = lerRoadmap(raiz);
  const dataRoadmap = dataDoRoadmap(raiz);
  const adrs = lerAdrs(raiz);
  const nenhumReal = !Object.values(roadmap.specs).some((s) => s.nivel === 'real');

  // ----- mapa de destinos (caminho do repositório e referência dominio/nome -> URL do site)
  const mapa = new Map();
  const refs = new Map(); // dominio/nome -> [urls]
  const addRef = (id, url) => refs.set(id, [...(refs.get(id) ?? []), url]);

  const specsSite = [];
  for (const s of SECOES) for (const id of s.specs) {
    if (!roadmap.specs[id]) throw new Error(`sync: spec ${id} (seção ${s.slug}) não está no ROADMAP`);
    if (!existsSync(join(raiz, 'docs/specs', id, 'spec.md'))) throw new Error(`sync: falta docs/specs/${id}/spec.md`);
    const nome = id.split('/')[1];
    const url = `/docs/decisoes/specs/${s.slug}/${nome}`;
    mapa.set(`docs/specs/${id}/spec.md`, url);
    mapa.set(`docs/specs/${id}`, url);
    addRef(id, url);
    specsSite.push({ secao: s.slug, id, nome, url, antiga: `/tecnico/${s.slug}/${nome}` });
  }
  for (const a of adrs) { mapa.set(a.fonte, a.pagina); addRef(a.id, a.pagina); }
  mapa.set('docs/specs/ROADMAP.md', '/docs/referencia/estado-do-projeto');
  for (const s of SECOES) for (const d of s.docs) {
    if (!existsSync(join(raiz, d.fonte))) throw new Error(`sync: falta ${d.fonte}`);
    const g = grupoDoc(d);
    const url = `/docs/${g}/${d.slug}`;
    if ([...mapa.values()].includes(url)) throw new Error(`sync: página duplicada ${url}`);
    mapa.set(d.fonte, url);
  }
  // ambiguidade spec/ADR com o mesmo id: não vira link automático (ex.: estacao/edicao-workstation)
  const ambiguos = new Set([...refs].filter(([, v]) => v.length > 1).map(([k]) => k));

  rmSync(saida, { recursive: true, force: true });
  mkdirSync(saida, { recursive: true });
  rmSync(saidaProduto, { recursive: true, force: true });
  mkdirSync(saidaProduto, { recursive: true });

  const paginas = []; // {url, titulo}
  const dadosSpecs = [];
  const dadosAdrs = [];
  const dadosDocs = [];
  const antigas = new Map(); // URL antiga (/tecnico/...) -> URL nova (/docs/...), para os redirecionamentos

  // ----- páginas de spec
  for (const { secao: slug, id, nome, url } of specsSite) {
    const fonte = `docs/specs/${id}/spec.md`;
    const bruto = lerTexto(join(raiz, fonte));
    const { titulo, resto } = tirarH1(bruto);
    const ctx = { raiz, fonte, mapa, refs, aviso, pagina: url };
    const corpo = converter(resto, ctx);
    const tituloLimpo = (titulo ?? nome).replace(/^Spec [a-z0-9-]+\/[a-z0-9-]+\s*[—-]\s*/i, '').replace(/`/g, '');
    const desc = resumir(primeiroParagrafo(secao(resto, '2\\. Objetivo')) || primeiroParagrafo(resto));
    const rm = roadmap.specs[id];
    const cab = bannerNivel(rm, dataRoadmap, nenhumReal)
      + `Fonte: ${linkFonte(fonte)}. Plano: ${linkFonte(`docs/specs/${id}/plan.md`)}. Tarefas: ${linkFonte(`docs/specs/${id}/tasks.md`)}.\n\n`;
    escreve(join(saida, 'decisoes', 'specs', slug, `${nome}.md`), frontmatter(tituloLimpo, desc) + cab + corpo);
    dadosSpecs.push({ id, secao: slug, titulo: tituloLimpo, pagina: url, onda: rm.onda, nivel: rm.nivel, nivelRotulo: NIVEIS[rm.nivel].rotulo, estado: rm.estado, evidencia: rm.evidencia, fonte, descricao: desc, antiga: specsSite.find((x) => x.id === id).antiga });
    paginas.push({ url, titulo: `Spec ${id}` });
  }

  // ----- documentos (READMEs, ESTUDOs, guias)
  for (const s of SECOES) for (const d of s.docs) {
    const bruto = lerTexto(join(raiz, d.fonte));
    const { titulo, resto } = tirarH1(bruto);
    const grupo = grupoDoc(d);
    const url = `/docs/${grupo}/${d.slug}`;
    const ctx = { raiz, fonte: d.fonte, mapa, refs, aviso, pagina: url, guia: d.guia };
    const corpo = converter(resto, ctx);
    const tituloFinal = anonimizar(d.titulo ?? (titulo ?? d.slug).replace(/`/g, ''));
    const desc = resumir(primeiroParagrafo(corpo));
    const nivelSpec = s.specs.map((id) => roadmap.specs[id]).filter(Boolean);
    const nota = nivelSpec.length
      ? `> **Nível de prova:** ${nivelSpec.map((x) => `${x.id}: ${NIVEIS[x.nivel].rotulo}`).join('; ')}${dataRoadmap ? ` (ROADMAP de ${dataRoadmap})` : ''}.${nenhumReal ? ' Nenhum resultado do repositório vem de máquina real.' : ''}\n\n`
      : '';
    const cab = `${nota}Fonte: ${linkFonte(d.fonte)}.\n\n`;
    escreve(join(saida, grupo, `${d.slug}.md`), frontmatter(tituloFinal, desc) + cab + corpo);
    dadosDocs.push({ secao: s.slug, grupo, slug: d.slug, titulo: tituloFinal, descricao: desc, pagina: url, fonte: d.fonte, antiga: `/tecnico/${s.slug}/${d.slug}` });
    paginas.push({ url, titulo: tituloFinal });
  }

  // ----- ADRs
  for (const a of adrs) {
    const { titulo, resto } = tirarH1(a.texto);
    const ctx = { raiz, fonte: a.fonte, mapa, refs, aviso, pagina: a.pagina };
    const corpo = converter(resto, ctx);
    const desc = resumir(primeiroParagrafo(secao(resto, 'Decisão')) || primeiroParagrafo(secao(resto, 'Contexto')));
    const cab = bannerAdr(a) + `Fonte: ${linkFonte(a.fonte)}.\n\n`;
    const tituloAdr = (titulo ?? a.nome).replace(/`/g, '');
    escreve(join(saida, 'decisoes', 'adr', a.dominio, `${a.nome}.md`), frontmatter(tituloAdr, desc) + cab + corpo);
    dadosAdrs.push({ id: a.id, dominio: a.dominio, titulo: tituloAdr, data: a.data, status: a.status, classe: a.classe, rotulo: ROTULO_STATUS[a.classe], pagina: a.pagina, paginaAntiga: a.paginaAntiga, fonte: a.fonte });
    paginas.push({ url: a.pagina, titulo: tituloAdr });
  }

  // referências ambíguas deixam de ser links: remove do mapa já usado (a conversão acima só linkou as únicas)
  void ambiguos;

  // ----- edições (dado curado + status vivo das ADRs)
  const edicoesFonte = JSON.parse(lerTexto(join(manual, 'edicoes.json')));
  const adrPorId = new Map(dadosAdrs.map((a) => [a.id, a]));
  const edicoes = edicoesFonte.map((e) => {
    const refsAdr = e.adrs.map((r) => {
      const a = adrPorId.get(r.id);
      if (!a) throw new Error(`sync: edicoes.json cita ADR inexistente ${r.id}`);
      return { id: r.id, papel: r.papel, status: a.status, classe: a.classe, rotulo: a.rotulo, pagina: a.pagina };
    });
    const rm = roadmap.specs[e.spec];
    if (!rm) throw new Error(`sync: edicoes.json cita spec fora do ROADMAP ${e.spec}`);
    return { ...e, adrs: refsAdr, nivel: rm.nivel, nivelRotulo: NIVEIS[rm.nivel].rotulo, estadoRoadmap: rm.estado, specPagina: mapa.get(`docs/specs/${e.spec}/spec.md`) ?? null };
  });

  // ----- marcadores e páginas manuais
  const tokens = montarTokens({ edicoes, dadosSpecs, dadosAdrs, roadmap, dataRoadmap, nenhumReal, adrPorId });
  const { versao, doArquivo } = lerVersao(raiz);
  const novidades = lerNovidades(raiz, versao, { raiz, mapa, refs, aviso });
  tokens.VERSAO = versao;
  tokens.NOVIDADES = novidades
    ? `${novidades.texto}\n\nTexto completo: [${novidades.fonte}](${urlGithub(raiz, novidades.fonte)}).`
    : `Esta versão não tem notas de lançamento no repositório.`;
  tokens.INDICE_ASSUNTOS = indiceTecnico(SECOES, dadosSpecs, dadosAdrs, dadosDocs);

  function aplicar(texto, extra = {}) {
    let r = texto;
    const todos = { ...tokens, ...extra };
    r = r.replace(/@@STATUS:([a-z0-9/-]+)@@/g, (_, id) => {
      const a = adrPorId.get(id);
      if (!a) throw new Error(`sync: marcador STATUS com ADR inexistente: ${id}`);
      return a.status.replace(/\.$/, '');
    });
    r = r.replace(/@@NIVEL:([a-z0-9/-]+)@@/g, (_, id) => {
      const d = dadosSpecs.find((x) => x.id === id);
      if (!d) throw new Error(`sync: marcador NIVEL com spec inexistente: ${id}`);
      return d.nivelRotulo;
    });
    r = r.replace(/@@([A-Z_]+)@@/g, (m, k) => {
      if (!(k in todos)) throw new Error(`sync: marcador desconhecido ${m}`);
      return todos[k];
    });
    return r;
  }

  const lerManual = (nome) => {
    const p = join(manual, `${nome}.mdx`);
    return existsSync(p) ? lerTexto(p) : null;
  };

  function membros(s) {
    const linhas = [];
    if (s.specs.length) {
      linhas.push('## Especificações\n');
      linhas.push('| Spec | Nível de prova |', '|---|---|');
      for (const id of s.specs) {
        const d = dadosSpecs.find((x) => x.id === id);
        linhas.push(linhaTabela(`[${id}](${d.pagina})`, d.nivelRotulo));
      }
      linhas.push('');
    }
    if (s.adrs.length) {
      linhas.push('## Decisões (ADRs)\n');
      linhas.push('| Decisão | Status |', '|---|---|');
      for (const id of s.adrs) {
        const a = adrPorId.get(id);
        if (!a) { aviso(`seção ${s.slug}: ADR ${id} não existe`); continue; }
        linhas.push(linhaTabela(`[${a.titulo}](${a.pagina})`, a.status.replace(/\.$/, '') + (a.classe === 'proposto' ? ' (proposta)' : '')));
      }
      linhas.push('');
    }
    if (s.docs.length) {
      linhas.push('## Documentos do repositório\n');
      for (const d of dadosDocs.filter((x) => x.secao === s.slug)) linhas.push(`- [${escMdx(d.titulo)}](${d.pagina})`);
      linhas.push('');
    }
    return linhas.join('\n');
  }

  for (const s of SECOES) {
    const man = lerManual(s.slug);
    let corpo;
    if (man) corpo = aplicar(man, { MEMBROS: membros(s) });
    else corpo = frontmatter(s.titulo, s.resumo) + `${s.resumo}\n\n${nenhumRealTexto(nenhumReal)}${membros(s)}`;
    escreve(join(saida, 'conceitos', s.slug + (man ? '.mdx' : '.md')), corpo);
    paginas.push({ url: `/docs/conceitos/${s.slug}`, titulo: s.titulo });
    antigas.set(`/tecnico/${s.slug}`, `/docs/conceitos/${s.slug}`);
  }

  // índice das decisões e especificações (por status e por assunto)
  {
    const man = lerManual('decisoes');
    const grupos = [['proposto', 'Propostas (ainda não são decisões)'], ['aceito', 'Aceitas pelo dono'], ['aceito-delegado', 'Aceitas por delegação'], ['substituido', 'Substituídas']];
    const linhas = [];
    for (const [classe, rot] of grupos) {
      const lista = dadosAdrs.filter((a) => a.classe === classe);
      if (!lista.length) continue;
      linhas.push(`### ${rot}\n`, '| Decisão | Domínio | Data | Status |', '|---|---|---|---|');
      for (const a of lista) linhas.push(linhaTabela(`[${a.titulo}](${a.pagina})`, a.dominio, a.data, a.status.replace(/\.$/, '')));
      linhas.push('');
    }
    const outras = dadosAdrs.filter((a) => !grupos.some(([c]) => c === a.classe));
    if (outras.length) {
      linhas.push('### Outras\n', '| Decisão | Domínio | Data | Status |', '|---|---|---|---|');
      for (const a of outras) linhas.push(linhaTabela(`[${a.titulo}](${a.pagina})`, a.dominio, a.data, a.status));
      linhas.push('');
    }
    const tabela = linhas.join('\n');
    const porAssunto = [];
    for (const sec of SECOES) {
      const lista = dadosSpecs.filter((x) => x.secao === sec.slug);
      if (!lista.length) continue;
      porAssunto.push(`### ${sec.titulo}\n`, '| Especificação | Nível de prova |', '|---|---|');
      for (const d of lista) porAssunto.push(linhaTabela(`[${escMdx(d.titulo)}](${d.pagina})`, d.nivelRotulo));
      porAssunto.push('');
    }
    escreve(join(saida, 'decisoes', 'index.mdx'), aplicar(man ?? '---\ntitle: Decisões e especificações\ndescription: ADRs e specs\n---\n\n@@ADRS_TABELA@@', { ADRS_TABELA: tabela, SPECS_TABELA: porAssunto.join('\n') }));
    const titulosDom = { estacao: 'Estação', aplicativos: 'Aplicativos', hardware: 'Hardware', laboratorio: 'Laboratório', produto: 'Produto' };
    const doms = [...new Set(dadosAdrs.map((a) => a.dominio))];
    for (const d of doms) escreve(join(saida, 'decisoes', 'adr', d, 'meta.json'), JSON.stringify({ title: titulosDom[d] ?? d }, null, 2) + '\n');
    escreve(join(saida, 'decisoes', 'adr', 'meta.json'), JSON.stringify({ title: 'Decisões (ADRs)', icon: 'Scale', pages: doms }, null, 2) + '\n');
    const secoesComSpec = SECOES.filter((x) => dadosSpecs.some((d) => d.secao === x.slug));
    for (const sec of secoesComSpec) escreve(join(saida, 'decisoes', 'specs', sec.slug, 'meta.json'), JSON.stringify({ title: sec.titulo }, null, 2) + '\n');
    escreve(join(saida, 'decisoes', 'specs', 'meta.json'), JSON.stringify({ title: 'Especificações', icon: 'ClipboardList', pages: secoesComSpec.map((x) => x.slug) }, null, 2) + '\n');
    escreve(join(saida, 'decisoes', 'meta.json'), JSON.stringify({ title: 'Decisões e especificações', icon: 'Scale', pages: ['index', 'adr', 'specs'] }, null, 2) + '\n');
    paginas.push({ url: '/docs/decisoes', titulo: 'Decisões e especificações' });
    antigas.set('/tecnico/decisoes', '/docs/decisoes');
  }

  // demais páginas manuais da raiz (início, estado, baixar, contribuir)
  for (const nome of MANUAIS_RAIZ) {
    if (SECOES.some((s) => s.slug === nome) || nome === 'decisoes') continue;
    const man = lerManual(nome);
    if (!man) throw new Error(`sync: falta conteudo-manual/${nome}.mdx`);
    const destino = DESTINO_MANUAL[nome];
    if (!destino) throw new Error(`sync: sem destino para conteudo-manual/${nome}.mdx`);
    escreve(join(saida, destino), aplicar(man));
    paginas.push({ url: urlDeDestino(destino), titulo: nome });
    antigas.set(nome === 'index' ? '/tecnico' : `/tecnico/${nome}`, urlDeDestino(destino));
  }

  // índice de cada grupo: texto do grupo (se houver em conteudo-manual/docs/<grupo>.mdx) e a lista das páginas
  const paginasDoGrupo = (g) => {
    if (g === 'conceitos') return SECOES.map((x) => ({ titulo: x.titulo, descricao: x.resumo, pagina: `/docs/conceitos/${x.slug}` }));
    const lista = dadosDocs.filter((d) => d.grupo === g).map((d) => ({ titulo: d.titulo, descricao: d.descricao, pagina: d.pagina }));
    const extra = { comecar: [{ titulo: 'Baixar e verificar', descricao: 'Por que ainda não há imagem publicada e como a verificação funcionará.', pagina: '/docs/comecar/baixar' }],
      guias: [{ titulo: 'Como contribuir', descricao: 'O caminho de uma mudança, do texto ao pull request.', pagina: '/docs/guias/contribuir' }],
      referencia: [{ titulo: 'Estado do projeto', descricao: 'A tabela do ROADMAP, com o nível de prova e a evidência de cada especificação.', pagina: '/docs/referencia/estado-do-projeto' }] }[g] ?? [];
    return [...extra, ...lista];
  };
  for (const g of GRUPOS) {
    if (g.slug === 'decisoes') continue;
    const lista = paginasDoGrupo(g.slug).map((x) => `- [${escMdx(x.titulo)}](${x.pagina})${x.descricao ? `: ${escMdx(x.descricao)}` : ''}`).join('\n');
    const man = lerManual(`docs/${g.slug}`);
    escreve(join(saida, g.slug, 'index.mdx'), man ? aplicar(man, { LISTA: lista }) : frontmatter(g.titulo, g.resumo) + `${g.resumo}\n\n${lista}\n`);
    escreve(join(saida, g.slug, 'meta.json'), JSON.stringify({ title: g.titulo, icon: g.icon, pages: g.slug === 'conceitos' ? ['index', ...SECOES.map((x) => x.slug)] : ['index', '...'] }, null, 2) + '\n');
    paginas.push({ url: `/docs/${g.slug}`, titulo: g.titulo });
  }

  // páginas de produto (conteudo-manual/produto): texto à mão, dados vivos por marcador
  for (const nome of PRODUTO) {
    const p = join(manual, 'produto', `${nome}.mdx`);
    if (!existsSync(p)) throw new Error(`sync: falta conteudo-manual/produto/${nome}.mdx`);
    escreve(join(saidaProduto, `${nome}.mdx`), aplicar(lerTexto(p)));
    paginas.push({ url: `/${nome}`, titulo: nome });
  }

  escreve(join(saida, 'meta.json'), JSON.stringify({ pages: ['index', ...GRUPOS.map((g) => g.slug)] }, null, 2) + '\n');

  // ----- JSON de dados
  const niveis = Object.fromEntries(Object.keys(NIVEIS).map((k) => [k, Object.values(roadmap.specs).filter((s) => s.nivel === k).length]));
  const json = {
    versao,
    geradoDe: { roadmap: 'docs/specs/ROADMAP.md', dataRoadmap },
    resumoRoadmap: roadmap.resumo,
    niveis,
    nenhumResultadoDeMaquinaReal: nenhumReal,
    edicoes,
    roadmap: Object.values(roadmap.specs).map((r) => ({ id: r.id, onda: r.onda, nivel: r.nivel })),
    specs: dadosSpecs,
    adrs: dadosAdrs,
    documentos: dadosDocs,
    paginas: paginas.map((p) => p.url).sort()
  };
  escreve(dados, JSON.stringify(json, null, 2) + '\n');
  for (const d of dadosSpecs) antigas.set(d.antiga, d.pagina);
  for (const d of dadosDocs) antigas.set(d.antiga, d.pagina);
  for (const a of dadosAdrs) antigas.set(a.paginaAntiga, a.pagina);
  escreve(redirecionamentos, JSON.stringify(Object.fromEntries([...antigas].sort()), null, 2) + '\n');
  // imagens presentes em public/img: o componente Imagem usa o fallback da marca para as que ainda não chegaram
  const imagens = existsSync(publicImg) ? readdirSync(publicImg).filter((f) => /\.(webp|png)$/.test(f)).sort() : [];
  escreve(imagensJson, JSON.stringify(imagens, null, 2) + '\n');
  escreve(versaoJson, JSON.stringify({ versao, doArquivoVersion: doArquivo, novidades: novidades ? { fonte: novidades.fonte } : null }, null, 2) + '\n');
  return { avisos, json, versao, redirecionamentos: Object.fromEntries(antigas) };
}

/** Índice da documentação técnica por assunto (a ordem e os rótulos vêm de SECOES). */
function indiceTecnico(secoes, specs, adrs, docs) {
  const linhas = ['| Assunto | O que reúne | Specs | Documentos |', '|---|---|---|---|'];
  for (const s of secoes) {
    const ns = specs.filter((x) => x.secao === s.slug).length;
    const nd = docs.filter((x) => x.secao === s.slug).length;
    linhas.push(linhaTabela(`[${s.titulo}](/docs/conceitos/${s.slug})`, s.resumo, String(ns), String(nd)));
  }
  const propostas = adrs.filter((a) => a.classe === 'proposto').length;
  linhas.push('', `Decisões: [${adrs.length} ADRs](/docs/decisoes), das quais ${propostas} estão como proposta.`);
  return linhas.join('\n');
}

function nenhumRealTexto(nenhumReal) {
  return nenhumReal ? '> Nenhum resultado do repositório vem de máquina real. O nível de prova de cada spec está nas tabelas abaixo.\n\n' : '';
}

function montarTokens({ edicoes, dadosSpecs, dadosAdrs, roadmap, dataRoadmap, nenhumReal }) {
  const linhasEd = ['| Edição | Para quem | Piso de hardware | Imagem | Situação da decisão | Nível de prova |', '|---|---|---|---|---|---|'];
  for (const e of edicoes) {
    const situ = e.adrs.map((a) => `${a.papel}: [${a.rotulo}](${a.pagina})${a.classe === 'proposto' ? ' (proposta)' : ''}`).join(QUEBRA);
    linhasEd.push(linhaTabela(`**${e.nome}**`, e.publico, e.piso, e.imagem, situ, e.nivelRotulo));
  }
  const estado = ['| Spec | Onda | Nível de prova | Evidência |', '|---|---|---|---|'];
  const todas = Object.values(roadmap.specs);
  const noSite = new Map(dadosSpecs.map((d) => [d.id, d]));
  for (const s of todas.filter((x) => noSite.has(x.id))) {
    const d = noSite.get(s.id);
    estado.push(linhaTabela(`[${s.id}](${d.pagina})`, s.onda.replace(/^Onda (\d+):.*/, 'Onda $1'), NIVEIS[s.nivel].rotulo, s.evidencia || s.estado));
  }
  const contagem = {};
  for (const s of todas) contagem[s.nivel] = (contagem[s.nivel] ?? 0) + 1;
  const proporcao = Object.entries(contagem).map(([k, v]) => `${v} ${NIVEIS[k].curto}`).join(', ');
  const propostas = dadosAdrs.filter((a) => a.classe === 'proposto').length;
  return {
    EDICOES_TABELA: linhasEd.join('\n'),
    ESTADO_TABELA: estado.join('\n'),
    ESTADO_LEGENDA: escMdx(roadmap.legenda),
    ESTADO_RESUMO: escMdx(roadmap.resumo),
    ESTADO_CONTAGEM: `${todas.length} specs no ROADMAP: ${proporcao}.`,
    DATA_ROADMAP: dataRoadmap ?? 'data não disponível neste ambiente',
    NENHUM_REAL: nenhumReal ? 'Nenhum resultado do repositório vem de máquina real.' : 'Há resultados de máquina real: veja a tabela por spec.',
    ADRS_PROPOSTAS: String(propostas),
    ADRS_TOTAL: String(dadosAdrs.length),
    MEMBROS: ''
  };
}

if (process.argv[1] && resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  const { avisos, json } = gerar();
  for (const a of avisos) console.warn(`aviso: ${a}`);
  console.log(`sync: ${json.specs.length} specs, ${json.adrs.length} ADRs, ${json.documentos.length} documentos, ${json.paginas.length} páginas`);
}
