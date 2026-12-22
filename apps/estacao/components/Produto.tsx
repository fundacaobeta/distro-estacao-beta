import type { ReactNode } from 'react';
import Link from 'next/link';
import { ChevronRight } from 'lucide-react';
import { edicoes } from '@/lib/dados';
import { Imagem } from './Imagem';
import { Selo } from './Selo';

const ALT_EDICAO: Record<string, string> = {
  Lite: 'Ilustração: notebook antigo aberto, com colinas na tela e uma brisa leve ao redor',
  Comum: 'Ilustração: balcão de atendimento com computador, cadeira, bandeja de documentos e uma planta',
  Escolar: 'Ilustração: três mesas com computadores diante de um quadro vazio, com livros ao lado',
  Workstation: 'Ilustração: gabinete potente, monitor com um modelo tridimensional e duas engrenagens'
};

/** Lista numerada visual, para passos curtos. */
export function Passos({ children }: { children: ReactNode }) {
  return <ol className="not-prose my-6 space-y-4 [counter-reset:passo]">{children}</ol>;
}

export function Passo({ titulo, children }: { titulo: string; children?: ReactNode }) {
  return (
    <li className="relative pl-12 [counter-increment:passo] before:absolute before:left-0 before:top-0 before:flex before:size-8 before:items-center before:justify-center before:rounded-full before:bg-estacao before:text-sm before:font-semibold before:text-white before:content-[counter(passo)]">
      <p className="text-base font-semibold">{titulo}</p>
      {children ? <div className="text-fd-muted-foreground mt-1 text-sm leading-6 [&_a]:underline [&_a]:underline-offset-4">{children}</div> : null}
    </li>
  );
}

/** Pergunta e resposta recolhíveis, acessíveis por teclado (details/summary nativos). */
export function Pergunta({ titulo, children }: { titulo: string; children: ReactNode }) {
  return (
    <details className="not-prose border-fd-border bg-fd-card group my-3 rounded-xl border px-5 py-4">
      <summary className="flex cursor-pointer list-none items-center justify-between gap-4 text-base font-semibold">
        {titulo}
        <ChevronRight className="text-fd-primary size-4 shrink-0 transition-transform group-open:rotate-90" aria-hidden />
      </summary>
      <div className="text-fd-foreground/90 mt-3 space-y-2 text-sm leading-7 [&_a]:underline [&_a]:underline-offset-4">{children}</div>
    </details>
  );
}

type Etapa = { titulo: string; texto: ReactNode; situacao: 'feito' | 'aqui' | 'depois' };

/** Linha do tempo simples, sem datas: só a ordem e onde o projeto está. */
export function LinhaDoTempo({ etapas }: { etapas: Etapa[] }) {
  const rotulo = { feito: 'Feito no papel e em contêiner', aqui: 'Estamos aqui', depois: 'Depois' } as const;
  return (
    <ol className="not-prose my-8 border-fd-border relative space-y-6 border-l-2 pl-8">
      {etapas.map((e) => (
        <li key={e.titulo} className="relative">
          <span
            className={`absolute -left-[2.6rem] top-1 flex size-5 items-center justify-center rounded-full border-2 ${e.situacao === 'depois' ? 'border-fd-border bg-fd-background' : 'border-estacao bg-estacao'}`}
            aria-hidden
          >
            {e.situacao === 'aqui' ? <span className="size-2 rounded-full bg-white" /> : null}
          </span>
          <p className="text-xs font-semibold uppercase tracking-wider text-fd-primary">{rotulo[e.situacao]}</p>
          <p className="mt-0.5 text-base font-semibold">{e.titulo}</p>
          <div className="text-fd-muted-foreground mt-1 text-sm leading-6 [&_a]:underline [&_a]:underline-offset-4">{e.texto}</div>
        </li>
      ))}
    </ol>
  );
}

/** Cartões das quatro edições, lidos do cadastro (edicoes.json) e das ADRs pelo sync. */
export function CartoesEdicoes() {
  return (
    <ul className="not-prose my-6 grid gap-4 sm:grid-cols-2">
      {edicoes.map((e) => (
        <li key={e.nome} className="border-fd-border bg-fd-card hover:border-fd-primary flex flex-col overflow-hidden rounded-2xl border transition-colors">
          <Imagem nome={`edicao-${e.nome.toLowerCase()}`} alt={ALT_EDICAO[e.nome] ?? `Ilustração da edição ${e.nome}`} width={1200} height={900} className="rounded-none" />
          <div className="flex flex-1 flex-col p-5">
          <h3 className="font-heading text-xl font-semibold">{e.nome}</h3>
          <p className="mt-2 text-sm leading-6">{e.publico}</p>
          <dl className="mt-4 space-y-2 text-sm">
            <div>
              <dt className="text-fd-muted-foreground text-xs font-semibold uppercase tracking-wider">Piso de hardware</dt>
              <dd>{e.piso}</dd>
            </div>
            <div>
              <dt className="text-fd-muted-foreground text-xs font-semibold uppercase tracking-wider">Imagem</dt>
              <dd>{e.imagem}</dd>
            </div>
          </dl>
          <div className="mt-4 flex flex-wrap items-center gap-2 pt-1">
            <Selo spec={e.spec} />
            {e.adrs.map((a) => (
              <Link
                key={a.id}
                href={a.pagina}
                className={`rounded-full border px-2.5 py-0.5 text-xs font-semibold ${a.classe === 'proposto' ? 'border-dashed' : ''} border-fd-border text-fd-muted-foreground hover:text-fd-foreground`}
              >
                {a.papel}: {a.rotulo}
              </Link>
            ))}
          </div>
          </div>
        </li>
      ))}
    </ul>
  );
}
