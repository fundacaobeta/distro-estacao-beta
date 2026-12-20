// Ilustrações feitas à mão em SVG, sem biblioteca e sem imagem de terceiros.
// As cores vêm dos tokens do tema (claro e escuro). Cada figura tem título, descrição e legenda em texto.
import type { ReactNode } from 'react';

const caixa = 'fill-fd-card stroke-fd-border';
const destaque = 'fill-fd-primary/10 stroke-fd-primary';
const texto = 'fill-fd-foreground';
const suave = 'fill-fd-muted-foreground';
const linha = 'stroke-fd-muted-foreground';

function Figura({ id, titulo, descricao, legenda, viewBox, children, maxW = 'max-w-3xl' }: { id: string; titulo: string; descricao: string; legenda: string; viewBox: string; children: ReactNode; maxW?: string }) {
  return (
    <figure className={`not-prose mx-auto my-8 w-full ${maxW}`}>
      <svg viewBox={viewBox} role="img" aria-labelledby={`${id}-t ${id}-d`} className="h-auto w-full">
        <title id={`${id}-t`}>{titulo}</title>
        <desc id={`${id}-d`}>{descricao}</desc>
        <defs>
          <marker id={`${id}-seta`} viewBox="0 0 10 10" refX="9" refY="5" markerWidth="7" markerHeight="7" orient="auto-start-reverse">
            <path d="M0 0 L10 5 L0 10 z" className="fill-fd-muted-foreground" />
          </marker>
        </defs>
        {children}
      </svg>
      <figcaption className="text-fd-muted-foreground mt-2 text-sm leading-6">{legenda}</figcaption>
    </figure>
  );
}

/** Monitor pequeno, usado para representar uma estação. */
function Monitor({ x, y, rotulo }: { x: number; y: number; rotulo?: string }) {
  return (
    <g>
      <rect x={x} y={y} width="52" height="36" rx="5" className={caixa} strokeWidth="1.5" />
      <rect x={x + 6} y={y + 6} width="40" height="22" rx="2" className="fill-fd-primary/15" />
      <rect x={x + 21} y={y + 36} width="10" height="6" className="fill-fd-muted-foreground" />
      <rect x={x + 14} y={y + 42} width="24" height="3" rx="1.5" className="fill-fd-muted-foreground" />
      {rotulo ? <text x={x + 26} y={y + 62} textAnchor="middle" className={`${suave} text-[12px]`}>{rotulo}</text> : null}
    </g>
  );
}

/** Ilustração da página inicial: estações, servidor da prefeitura, repositório de configuração e Fundação. */
export function IlustracaoInicio() {
  const pecas = ['Identidade', 'Gestão', 'Servidores', 'Segurança'];
  return (
    <Figura
      id="ilu-inicio"
      titulo="Como o BETA Alicerce se encaixa na prefeitura"
      descricao="Três computadores, as estações, conversam com um servidor da prefeitura que tem quatro peças: identidade, gestão, servidores e segurança. Acima do servidor, um repositório de configuração em Git, com pacote assinado, define o que cada peça faz. À direita, a Fundação Beta recebe só contagens por prefeitura."
      legenda="Linha cheia: troca de dados. Linha tracejada: configuração que desce do repositório da prefeitura, e contagens que sobem à Fundação."
      viewBox="0 0 600 400"
      maxW="max-w-xl"
    >
      <rect x="150" y="14" width="300" height="62" rx="12" className={caixa} strokeWidth="1.5" strokeDasharray="6 5" />
      <text x="300" y="42" textAnchor="middle" className={`${texto} text-[16px] font-semibold`}>Configuração como código</text>
      <text x="300" y="62" textAnchor="middle" className={`${suave} text-[13px]`}>Git da prefeitura, pacote assinado</text>
      <line x1="300" y1="76" x2="300" y2="132" className={linha} strokeWidth="2" strokeDasharray="6 5" markerEnd="url(#ilu-inicio-seta)" />

      <rect x="190" y="134" width="220" height="196" rx="14" className={destaque} strokeWidth="2" />
      <text x="300" y="162" textAnchor="middle" className={`${texto} text-[16px] font-semibold`}>Servidor da prefeitura</text>
      {pecas.map((p, i) => (
        <g key={p}>
          <rect x="208" y={176 + i * 36} width="184" height="30" rx="7" className={caixa} strokeWidth="1.2" />
          <circle cx="226" cy={191 + i * 36} r="5" className="fill-fd-primary" />
          <text x="242" y={196 + i * 36} className={`${texto} text-[14px]`}>{p}</text>
        </g>
      ))}

      <rect x="6" y="162" width="136" height="150" rx="14" className={caixa} strokeWidth="1.5" />
      <Monitor x={18} y={176} />
      <Monitor x={74} y={176} />
      <Monitor x={46} y={236} />
      <text x="74" y="304" textAnchor="middle" className={`${texto} text-[14px] font-semibold`}>Estações</text>
      <line x1="144" y1="232" x2="188" y2="232" className={linha} strokeWidth="2" markerStart="url(#ilu-inicio-seta)" markerEnd="url(#ilu-inicio-seta)" />

      <rect x="456" y="176" width="138" height="104" rx="14" className={caixa} strokeWidth="1.5" />
      <text x="525" y="208" textAnchor="middle" className={`${texto} text-[15px] font-semibold`}>Fundação Beta</text>
      <text x="525" y="230" textAnchor="middle" className={`${suave} text-[12px]`}>só contagens por</text>
      <text x="525" y="246" textAnchor="middle" className={`${suave} text-[12px]`}>prefeitura, sem dado</text>
      <text x="525" y="262" textAnchor="middle" className={`${suave} text-[12px]`}>de pessoa</text>
      <line x1="412" y1="228" x2="454" y2="228" className={linha} strokeWidth="2" strokeDasharray="6 5" markerEnd="url(#ilu-inicio-seta)" />

      <text x="300" y="360" textAnchor="middle" className={`${suave} text-[13px]`}>Cada prefeitura é um tenant: o próprio servidor,</text>
      <text x="300" y="378" textAnchor="middle" className={`${suave} text-[13px]`}>o próprio repositório e os próprios dados.</text>
    </Figura>
  );
}

/** Portes P, M e G, do plano dos serviços de base. */
export function IlustracaoPortes() {
  const no = (x: number, y: number, r?: string) => (
    <g key={`${x}-${y}`}>
      <rect x={x} y={y} width="56" height="30" rx="5" className={caixa} strokeWidth="1.3" />
      <circle cx={x + 10} cy={y + 15} r="3.5" className="fill-fd-primary" />
      <rect x={x + 20} y={y + 9} width="28" height="4" rx="2" className="fill-fd-muted-foreground" opacity="0.6" />
      <rect x={x + 20} y={y + 17} width="20" height="4" rx="2" className="fill-fd-muted-foreground" opacity="0.4" />
      {r ? <text x={x + 28} y={y + 46} textAnchor="middle" className={`${suave} text-[11px]`}>{r}</text> : null}
    </g>
  );
  const coluna = (x: number, letra: string, quem: string, linhas: string[]) => (
    <g>
      <rect x={x} y="10" width="196" height="300" rx="14" className={caixa} strokeWidth="1.5" />
      <text x={x + 98} y="50" textAnchor="middle" className="fill-fd-primary text-[30px] font-semibold">{letra}</text>
      <text x={x + 98} y="74" textAnchor="middle" className={`${texto} text-[14px] font-semibold`}>{quem}</text>
      {linhas.map((l, i) => (
        <text key={l} x={x + 98} y={286 - (linhas.length - 1 - i) * 17} textAnchor="middle" className={`${suave} text-[12px]`}>{l}</text>
      ))}
    </g>
  );
  return (
    <Figura
      id="ilu-portes"
      titulo="Portes P, M e G do servidor"
      descricao="Três colunas. Porte P, até 100 computadores sem equipe de TI: um servidor só. Porte M, até 2 mil computadores: dois servidores, um para arquivos e impressão e outro para implantação e espelho. Porte G, como Betim: serviços separados por função, com espelho nas unidades grandes."
      legenda="Os portes vêm do plano dos serviços de base. Eles dimensionam o desenho; nenhum porte foi medido em hardware real."
      viewBox="0 0 640 320"
      maxW="max-w-3xl"
    >
      {coluna(8, 'P', 'até 100 PCs, sem TI', ['Um nó só', 'Backup em disco externo', 'e cópia remota cifrada'])}
      {no(78, 104, 'tudo junto')}
      {coluna(222, 'M', 'até 2 mil PCs', ['Dois nós, réplica do diretório', 'Backup local, remoto', 'e imutável'])}
      {no(250, 104, 'arquivos e impressão')}
      {no(318, 104, 'implantação e espelho')}
      {coluna(436, 'G', 'Betim, estado', ['Serviços separados por função', 'Espelho nas unidades grandes', 'Backup com cópia imutável'])}
      {no(456, 104, 'identidade')}
      {no(516, 104, 'aplicação')}
      {no(576, 104, 'DNS')}
      {no(456, 160, 'arquivos')}
      {no(516, 160, 'espelho')}
      {no(576, 160, 'detecção')}
    </Figura>
  );
}

/** Os três estágios de prova e onde o projeto está. */
export function IlustracaoEstagios() {
  const etapas = [
    { x: 20, t: 'Só documento', s: 'spec, plano e tarefas', ativo: false },
    { x: 220, t: 'Provado em contêiner', s: 'código e medição no laboratório', ativo: true },
    { x: 420, t: 'Provado em máquina real', s: 'hardware e sistema reais', ativo: false }
  ];
  return (
    <Figura
      id="ilu-estagios"
      titulo="Os três estágios de prova"
      descricao="Uma linha com três estágios: só documento, provado em contêiner e provado em máquina real. O projeto está no segundo estágio. O terceiro, máquina real, ainda não tem nenhum item."
      legenda="A maior parte das peças do Alicerce está no segundo estágio. Nenhuma está no terceiro."
      viewBox="0 0 640 200"
    >
      <line x1="60" y1="70" x2="580" y2="70" className={linha} strokeWidth="3" />
      {etapas.map((e, i) => (
        <g key={e.t}>
          <circle cx={e.x + 80} cy="70" r="18" className={e.ativo ? 'fill-fd-primary stroke-fd-primary' : 'fill-fd-background stroke-fd-muted-foreground'} strokeWidth="3" strokeDasharray={i === 2 ? '5 4' : undefined} />
          <text x={e.x + 80} y="76" textAnchor="middle" className={`${e.ativo ? 'fill-fd-primary-foreground' : texto} text-[16px] font-semibold`}>{i + 1}</text>
          <text x={e.x + 80} y="120" textAnchor="middle" className={`${texto} text-[15px] font-semibold`}>{e.t}</text>
          <text x={e.x + 80} y="140" textAnchor="middle" className={`${suave} text-[12px]`}>{e.s}</text>
        </g>
      ))}
      <rect x="216" y="14" width="168" height="26" rx="13" className="fill-fd-primary" />
      <text x="300" y="32" textAnchor="middle" className="fill-fd-primary-foreground text-[13px] font-semibold">Estamos aqui</text>
      <text x="500" y="172" textAnchor="middle" className={`${suave} text-[12px]`}>nenhum item neste estágio</text>
    </Figura>
  );
}

/** Onde cada defesa age, do software que chega até o alerta. */
export function IlustracaoDefesas() {
  const itens = [
    { t: 'Software', s: 'chega assinado', i: 'M12 3l7 3v5c0 5-3 8-7 10-4-2-7-5-7-10V6z' },
    { t: 'Estação', s: 'travas e login', i: 'M4 5h16v11H4zM9 20h6M12 16v4' },
    { t: 'Rede', s: 'DNS com filtro', i: 'M3 12a9 9 0 0 1 18 0M6 12a6 6 0 0 1 12 0M9 12a3 3 0 0 1 6 0M12 12v.01' },
    { t: 'Arquivos e e-mail', s: 'antivírus', i: 'M5 4h10l4 4v12H5zM15 4v4h4M9 13l2 2 4-4' },
    { t: 'Servidor', s: 'detecção e alerta', i: 'M4 5h16v5H4zM4 14h16v5H4zM8 7.5h.01M8 16.5h.01' }
  ];
  return (
    <Figura
      id="ilu-defesas"
      titulo="Onde cada defesa age"
      descricao="Cinco etapas em sequência. O software chega assinado. A estação tem travas e login controlado. A rede passa pelo DNS com filtro. Arquivos e e-mail passam pelo antivírus. O servidor detecta e alerta."
      legenda="Cada etapa é uma peça separada, opcional por prefeitura. O nível de prova de cada uma está na página Peças e portes."
      viewBox="0 0 700 150"
      maxW="max-w-4xl"
    >
      {itens.map((it, k) => (
        <g key={it.t} transform={`translate(${k * 140 + 6} 0)`}>
          <rect x="0" y="10" width="124" height="130" rx="12" className={k === 4 ? destaque : caixa} strokeWidth="1.5" />
          <g transform="translate(38 26) scale(2)" fill="none" strokeWidth="1.5" strokeLinecap="round" strokeLinejoin="round" className="stroke-fd-primary">
            <path d={it.i} />
          </g>
          <text x="62" y="96" textAnchor="middle" className={`${texto} text-[13px] font-semibold`}>{it.t}</text>
          <text x="62" y="116" textAnchor="middle" className={`${suave} text-[12px]`}>{it.s}</text>
          {k < itens.length - 1 ? <line x1="126" y1="75" x2="138" y2="75" className={linha} strokeWidth="2" markerEnd="url(#ilu-defesas-seta)" /> : null}
        </g>
      ))}
    </Figura>
  );
}
