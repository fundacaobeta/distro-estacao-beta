import type { ReactNode } from 'react';

/*
 * Ilustrações próprias da Estação Beta, desenhadas à mão em SVG. Usam só as cores do tema
 * (variáveis do Fumadocs), então funcionam no tema claro e no escuro. Cada uma tem título e
 * descrição para leitor de tela, e o texto importante também está na página.
 */

const CARD = 'var(--color-fd-card)';
const BORDA = 'var(--color-fd-border)';
const DESTAQUE = 'var(--color-fd-primary)';
const MUTED = 'var(--color-fd-muted-foreground)';

function Figura({ id, titulo, descricao, largura, altura, children, legenda }: { id: string; titulo: string; descricao: string; largura: number; altura: number; children: ReactNode; legenda?: string }) {
  return (
    <figure className="not-prose my-8">
      <div tabIndex={0} role="region" aria-label={`${titulo} (rolável)`} className="border-fd-border bg-fd-background overflow-x-auto rounded-2xl border p-3 sm:p-5">
        <svg
          viewBox={`0 0 ${largura} ${altura}`}
          role="img"
          aria-labelledby={`${id}-t ${id}-d`}
          className="text-fd-foreground mx-auto h-auto w-full min-w-[34rem]"
          style={{ maxWidth: largura }}
          fontFamily="inherit"
        >
          <title id={`${id}-t`}>{titulo}</title>
          <desc id={`${id}-d`}>{descricao}</desc>
          <defs>
            <marker id={`${id}-seta`} viewBox="0 0 10 10" refX="8" refY="5" markerWidth="7" markerHeight="7" orient="auto-start-reverse">
              <path d="M0 0 L10 5 L0 10 z" fill={DESTAQUE} />
            </marker>
          </defs>
          {children}
        </svg>
      </div>
      {legenda ? <figcaption className="text-fd-muted-foreground mt-2 text-center text-sm">{legenda}</figcaption> : null}
    </figure>
  );
}

type CaixaProps = { x: number; y: number; w: number; h: number; titulo: string; linhas?: string[]; destaque?: boolean; tracejada?: boolean };

function Caixa({ x, y, w, h, titulo, linhas = [], destaque, tracejada }: CaixaProps) {
  const cx = x + w / 2;
  const ini = y + h / 2 - ((linhas.length) * 9) - 2;
  return (
    <g>
      <rect x={x} y={y} width={w} height={h} rx={14} fill={destaque ? 'color-mix(in srgb, var(--color-fd-primary) 12%, var(--color-fd-card))' : CARD} stroke={destaque ? DESTAQUE : BORDA} strokeWidth={destaque ? 2 : 1.5} strokeDasharray={tracejada ? '6 5' : undefined} />
      <text x={cx} y={linhas.length ? ini : y + h / 2 + 5} textAnchor="middle" fontSize={16} fontWeight={600} fill="currentColor">
        {titulo}
      </text>
      {linhas.map((l, i) => (
        <text key={l} x={cx} y={ini + 22 + i * 18} textAnchor="middle" fontSize={13.5} fill={MUTED}>
          {l}
        </text>
      ))}
    </g>
  );
}

function Seta({ id, x1, y1, x2, y2, rotulo, rx, ry }: { id: string; x1: number; y1: number; x2: number; y2: number; rotulo?: string; rx?: number; ry?: number }) {
  return (
    <g>
      <line x1={x1} y1={y1} x2={x2} y2={y2} stroke={DESTAQUE} strokeWidth={2.2} markerEnd={`url(#${id}-seta)`} />
      {rotulo ? (
        <text x={rx ?? (x1 + x2) / 2} y={ry ?? (y1 + y2) / 2 - 8} textAnchor="middle" fontSize={12.5} fill={MUTED}>
          {rotulo}
        </text>
      ) : null}
    </g>
  );
}

/** Home: da TI até as máquinas, com o Windows em convivência. */
export function DiagramaVisaoGeral() {
  const id = 'visao';
  return (
    <Figura
      id={id}
      largura={760}
      altura={290}
      titulo="Como a Estação Beta chega às máquinas"
      descricao="A TI do órgão escreve a configuração como código num repositório. Um pacote assinado gerado desse repositório chega às estações. As quatro edições, Lite, Comum, Escolar e Workstation, rodam nas mesas. As máquinas que continuam em Windows recebem um kit de instalação e de políticas."
      legenda="A TI define, a Estação aplica. O usuário comum usa o que a TI aprovou."
    >
      <Caixa x={10} y={50} w={170} h={120} titulo="TI do órgão" linhas={['escreve a configuração', 'como código, revisável']} />
      <Seta id={id} x1={182} y1={110} x2={290} y2={110} rotulo="pacote assinado" ry={98} />
      <Caixa x={292} y={20} w={230} h={180} titulo="Estação Beta" linhas={['instalada por perfil de uso', 'travas e políticas da TI', 'navegador e escritório', 'definidos pelo catálogo']} destaque />
      <Seta id={id} x1={524} y1={110} x2={580} y2={110} />
      <g>
        {['Lite', 'Comum', 'Escolar', 'Workstation'].map((n, i) => (
          <g key={n}>
            <rect x={582} y={20 + i * 46} width={168} height={38} rx={10} fill={CARD} stroke={BORDA} strokeWidth={1.5} />
            <text x={666} y={44 + i * 46} textAnchor="middle" fontSize={15} fontWeight={600} fill="currentColor">
              {n}
            </text>
          </g>
        ))}
      </g>
      <Caixa x={292} y={226} w={230} h={54} titulo="Windows em convivência" tracejada />
      <Seta id={id} x1={150} y1={172} x2={290} y2={246} />
      <text x={582} y={230} fontSize={13.5} fill={MUTED}>
        <tspan x={582} dy={0}>Kit Windows: instalação e</tspan>
        <tspan x={582} dy={18}>políticas para as máquinas</tspan>
        <tspan x={582} dy={18}>que não saem do Windows.</tspan>
      </text>
    </Figura>
  );
}

/** Como funciona: do hardware à máquina instalada. */
export function DiagramaInstalacao() {
  const id = 'instalacao';
  return (
    <Figura
      id={id}
      largura={760}
      altura={200}
      titulo="Do hardware à máquina pronta"
      descricao="Quatro passos: o instalador lê o hardware e sugere a edição; pergunta o uso da máquina; aplica o perfil escolhido, que é um conjunto de pacotes e políticas; no primeiro boot, confere de novo o que foi instalado."
      legenda="O instalador decide e registra; o motor só executa o que foi registrado."
    >
      <Caixa x={6} y={40} w={160} h={110} titulo="1. Lê a máquina" linhas={['RAM, CPU, disco', 'sugere a edição']} />
      <Seta id={id} x1={168} y1={95} x2={200} y2={95} />
      <Caixa x={202} y={40} w={170} h={110} titulo="2. Pergunta o uso" linhas={['atendimento, escola,', 'engenharia, quiosque…']} destaque />
      <Seta id={id} x1={374} y1={95} x2={406} y2={95} />
      <Caixa x={408} y={40} w={170} h={110} titulo="3. Aplica o perfil" linhas={['pacotes, políticas', 'e configuração']} />
      <Seta id={id} x1={580} y1={95} x2={598} y2={95} />
      <Caixa x={600} y={40} w={154} h={110} titulo="4. Primeiro boot" linhas={['confere de novo', 'e registra']} />
    </Figura>
  );
}

/** Segurança: o que o usuário comum pode e não pode. */
export function DiagramaTravas() {
  const id = 'travas';
  const bloqueios = ['Instalar programas', 'Rodar o que veio de /home', 'Gravar em pendrive', 'Extensões fora da lista'];
  return (
    <Figura
      id={id}
      largura={760}
      altura={250}
      titulo="O que o usuário comum pode e o que a TI controla"
      descricao="O usuário comum usa o catálogo aprovado pela TI e consegue ler pendrives. Instalar programas, executar arquivos de pastas do usuário, gravar em pendrive e adicionar extensões fora da lista dependem de pedido à TI, que registra a exceção."
      legenda="A regra é o efeito para quem usa: o que não está no catálogo precisa de pedido à TI."
    >
      <Caixa x={10} y={20} w={210} h={210} titulo="Usuário comum" linhas={['navegador gerenciado', 'escritório do catálogo', 'ler pendrive', 'sessão de trabalho']} />
      <g>
        <rect x={270} y={20} width={230} height={210} rx={14} fill="none" stroke={DESTAQUE} strokeWidth={2} strokeDasharray="8 6" />
        <text x={385} y={46} textAnchor="middle" fontSize={15} fontWeight={600} fill="currentColor">
          Precisa de pedido à TI
        </text>
        {bloqueios.map((b, i) => (
          <g key={b}>
            <rect x={286} y={62 + i * 40} width={198} height={32} rx={8} fill={CARD} stroke={BORDA} strokeWidth={1.5} />
            <path d={`M296 ${78 + i * 40} l8 0 M300 ${73 + i * 40} l0 10`} stroke={DESTAQUE} strokeWidth={2} strokeLinecap="round" transform={`rotate(45 300 ${78 + i * 40})`} />
            <text x={314} y={83 + i * 40} fontSize={13.5} fill="currentColor">
              {b}
            </text>
          </g>
        ))}
      </g>
      <Seta id={id} x1={500} y1={125} x2={548} y2={125} />
      <Caixa x={550} y={20} w={200} h={210} titulo="TI do órgão" linhas={['mantém o catálogo', 'libera por pedido', 'com prazo e registro']} destaque />
    </Figura>
  );
}

/** Edições: piso de RAM de cada edição. */
export function DiagramaEdicoes() {
  const id = 'edicoes';
  const barras = [
    { nome: 'Lite', gb: 2, nota: 'a partir de 2 GB' },
    { nome: 'Comum', gb: 4, nota: 'a partir de 4 GB' },
    { nome: 'Workstation', gb: 16, nota: '16 GB e GPU 3D (desenho proposto)' }
  ];
  const escala = 28;
  return (
    <Figura
      id={id}
      largura={760}
      altura={230}
      titulo="Piso de memória de cada edição"
      descricao="Lite a partir de 2 GB de RAM, Comum a partir de 4 GB, Workstation com 16 GB e placa gráfica com aceleração 3D, valor do desenho técnico que ainda é proposta. A Escolar não tem imagem própria: é uma política sobre a Comum ou a Lite e herda o piso da que usar."
      legenda="Pisos escritos nas decisões. Nenhum foi medido em máquina real."
    >
      {barras.map((b, i) => (
        <g key={b.nome}>
          <text x={10} y={40 + i * 48} fontSize={15} fontWeight={600} fill="currentColor">
            {b.nome}
          </text>
          <rect x={130} y={22 + i * 48} width={b.gb * escala} height={26} rx={7} fill={b.nome === 'Workstation' ? 'none' : DESTAQUE} stroke={DESTAQUE} strokeWidth={2} strokeDasharray={b.nome === 'Workstation' ? '6 5' : undefined} opacity={b.nome === 'Workstation' ? 1 : 0.85} />
          <text x={130 + b.gb * escala + 10} y={40 + i * 48} fontSize={13.5} fill={MUTED}>
            {b.nota}
          </text>
        </g>
      ))}
      <rect x={10} y={168} width={740} height={48} rx={12} fill={CARD} stroke={BORDA} strokeWidth={1.5} strokeDasharray="6 5" />
      <text x={380} y={197} textAnchor="middle" fontSize={14} fill="currentColor">
        <tspan fontWeight={600}>Escolar</tspan>: sem imagem própria. Política e perfil de laboratório sobre a Comum ou a Lite.
      </text>
    </Figura>
  );
}

/** Testar: o que o pendrive faz. */
export function DiagramaPendrive() {
  const id = 'pendrive';
  return (
    <Figura
      id={id}
      largura={760}
      altura={210}
      titulo="Como o pendrive de teste funciona"
      descricao="O pendrive dá boot na máquina. A candidata roda na memória RAM. Os discos internos da máquina ficam somente leitura e não são alterados. Os resultados são gravados numa partição do próprio pendrive."
      legenda="Os discos da máquina não são alterados. Os resultados ficam no pendrive."
    >
      <Caixa x={10} y={50} w={170} h={110} titulo="Pendrive" linhas={['menu de candidatas', 'partição de resultados']} />
      <Seta id={id} x1={182} y1={105} x2={260} y2={105} rotulo="boot" ry={94} />
      <Caixa x={262} y={20} w={230} h={170} titulo="Memória (RAM)" linhas={['a candidata roda aqui', 'testes e medições', 'mínimo de 4 GB']} destaque />
      <Seta id={id} x1={494} y1={105} x2={560} y2={105} />
      <Caixa x={562} y={50} w={190} h={110} titulo="Discos da máquina" linhas={['somente leitura', 'nada é gravado']} tracejada />
    </Figura>
  );
}

/** Estado: o caminho de documento a máquina real. */
export function DiagramaDegraus() {
  const id = 'degraus';
  const passos = ['Documento', 'Contêiner', 'Máquina real', 'Homologação', 'Versão 1.0'];
  return (
    <Figura
      id={id}
      largura={760}
      altura={150}
      titulo="Degraus de prova do projeto"
      descricao="Cinco degraus: documento, contêiner, máquina real, homologação em Betim e versão 1.0. O projeto está no degrau do contêiner. O degrau da máquina real ainda não foi alcançado."
      legenda="Hoje o projeto está no degrau do contêiner."
    >
      <line x1={70} y1={60} x2={690} y2={60} stroke={BORDA} strokeWidth={3} />
      <line x1={70} y1={60} x2={228} y2={60} stroke={DESTAQUE} strokeWidth={3} />
      {passos.map((p, i) => {
        const x = 70 + i * 155;
        const feito = i <= 1;
        return (
          <g key={p}>
            <circle cx={x} cy={60} r={i === 1 ? 17 : 12} fill={feito ? DESTAQUE : 'var(--color-fd-background)'} stroke={feito ? DESTAQUE : BORDA} strokeWidth={3} />
            {i === 1 ? <circle cx={x} cy={60} r={6} fill="var(--color-fd-background)" /> : null}
            <text x={x} y={104} textAnchor="middle" fontSize={14.5} fontWeight={i === 1 ? 700 : 500} fill="currentColor">
              {p}
            </text>
            {i === 1 ? (
              <text x={x} y={126} textAnchor="middle" fontSize={13} fill={DESTAQUE} fontWeight={600}>
                estamos aqui
              </text>
            ) : null}
          </g>
        );
      })}
    </Figura>
  );
}
