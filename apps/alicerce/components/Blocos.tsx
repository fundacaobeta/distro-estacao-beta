import type { ReactNode } from 'react';
import Link from 'next/link';
import { ChevronDown, icons } from 'lucide-react';
import { dados } from '@/lib/dados';
import { NivelEtiqueta } from '@/components/Lastro';

type Icone = keyof typeof icons;

function IconeTile({ nome }: { nome?: string }) {
  const I = nome && nome in icons ? icons[nome as Icone] : undefined;
  if (!I) return null;
  return (
    <span className="bg-fd-primary/10 text-fd-primary flex size-10 shrink-0 items-center justify-center rounded-lg">
      <I className="size-5" aria-hidden />
    </span>
  );
}

/** Passos numerados, em linha no desktop e em coluna no celular. */
export function Passos({ itens }: { itens: { titulo: string; texto: string; icone?: string }[] }) {
  return (
    <ol className="not-prose my-8 grid gap-4 sm:grid-cols-2 lg:grid-cols-4">
      {itens.map((p, i) => (
        <li key={p.titulo} className="border-fd-border bg-fd-card relative rounded-xl border p-4">
          <div className="mb-3 flex items-center gap-3">
            <IconeTile nome={p.icone} />
            <span className="text-fd-muted-foreground text-xs font-semibold tracking-wider uppercase">Passo {i + 1}</span>
          </div>
          <p className="font-heading mb-1 text-base font-semibold">{p.titulo}</p>
          <p className="text-fd-muted-foreground text-sm leading-6">{p.texto}</p>
        </li>
      ))}
    </ol>
  );
}

type PecaProps = {
  titulo: string;
  icone?: string;
  /** ids de spec, para mostrar estágio e link */
  specs?: string[];
  children: ReactNode;
};

/** Cartão de uma peça: o que faz, em que estágio está e onde ler o detalhe técnico. */
export function Peca({ titulo, icone, specs = [], children }: PecaProps) {
  const linhas = specs.map((id) => dados.specs.find((s) => s.id === id)).filter((s): s is NonNullable<typeof s> => Boolean(s));
  return (
    <div className="border-fd-border bg-fd-card flex flex-col rounded-xl border p-5">
      <div className="mb-3 flex items-center gap-3">
        <IconeTile nome={icone} />
        <h3 className="font-heading !m-0 text-lg font-semibold">{titulo}</h3>
      </div>
      <div className="text-fd-foreground flex-1 text-sm leading-6 [&_p]:my-2">{children}</div>
      {linhas.length ? (
        <ul className="mt-3 space-y-1.5 text-sm">
          {linhas.map((s) => (
            <li key={s.id} className="flex flex-wrap items-center gap-2">
              <NivelEtiqueta nivel={s.nivel} />
              <Link className="text-fd-primary underline underline-offset-4" href={s.rota}>Spec técnica</Link>
            </li>
          ))}
        </ul>
      ) : null}
    </div>
  );
}

export function GradePecas({ children }: { children: ReactNode }) {
  return <div className="not-prose my-6 grid gap-4 md:grid-cols-2">{children}</div>;
}

/** Pergunta e resposta que abrem e fecham com teclado, sem JavaScript. */
export function Pergunta({ titulo, children }: { titulo: string; children: ReactNode }) {
  return (
    <details className="not-prose border-fd-border bg-fd-card group my-3 rounded-xl border">
      <summary className="font-heading flex cursor-pointer list-none items-center justify-between gap-4 rounded-xl px-5 py-4 text-base font-semibold [&::-webkit-details-marker]:hidden">
        {titulo}
        <ChevronDown className="size-4 shrink-0 transition-transform group-open:rotate-180" aria-hidden />
      </summary>
      <div className="text-fd-foreground border-fd-border border-t px-5 py-4 text-sm leading-7 [&_a]:text-fd-primary [&_a]:underline [&_a]:underline-offset-4 [&_code]:bg-fd-muted [&_code]:rounded [&_code]:px-1 [&_p]:my-2 [&_ul]:my-2 [&_ul]:list-disc [&_ul]:pl-5">{children}</div>
    </details>
  );
}

/** Bloco de comandos para copiar. */
export function Comandos({ children, titulo }: { children: string; titulo?: string }) {
  return (
    <figure className="not-prose my-4">
      {titulo ? <figcaption className="text-fd-muted-foreground mb-1 text-xs font-semibold tracking-wider uppercase">{titulo}</figcaption> : null}
      <pre className="border-fd-border bg-fd-muted overflow-x-auto rounded-xl border p-4 text-[13px] leading-6" tabIndex={0}>
        <code>{children}</code>
      </pre>
    </figure>
  );
}
