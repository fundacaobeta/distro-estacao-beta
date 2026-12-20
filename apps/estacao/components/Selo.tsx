import { CheckCircle2, CircleDashed, FileText, Lock, PencilRuler } from 'lucide-react';
import type { ReactNode } from 'react';
import dados, { niveis, type Nivel } from '@/lib/dados';

const ROTULOS: Record<Exclude<Nivel, 'outro'>, { texto: string; Icon: typeof CheckCircle2; classe: string }> = {
  conteiner: { texto: 'Provado em contêiner', Icon: CheckCircle2, classe: 'border-estacao/40 bg-estacao/10 text-fd-primary' },
  desenho: { texto: 'Desenho com teste estático', Icon: PencilRuler, classe: 'border-estacao/30 bg-estacao/5 text-fd-primary' },
  documento: { texto: 'Só documento', Icon: FileText, classe: 'border-fd-border bg-fd-card text-fd-muted-foreground' },
  bloqueado: { texto: 'Bloqueado', Icon: Lock, classe: 'border-fd-border bg-fd-card text-fd-muted-foreground' },
  real: { texto: 'Provado em máquina real', Icon: CheckCircle2, classe: 'border-estacao/60 bg-estacao/15 text-fd-primary' }
};

/** Selo do estágio de uma spec, lido do ROADMAP (lib/dados.json). Mostra ícone e texto, nunca só cor. */
export function Selo({ spec, children }: { spec: string; children?: ReactNode }) {
  const s = dados.roadmap.find((x) => x.id === spec);
  if (!s) throw new Error(`Selo: spec fora dos dados: ${spec}`);
  const r = ROTULOS[s.nivel as Exclude<Nivel, 'outro'>] ?? { texto: 'Não classificado', Icon: CircleDashed, classe: 'border-fd-border' };
  return (
    <span className={`not-prose inline-flex items-center gap-1.5 rounded-full border px-2.5 py-0.5 text-xs font-semibold ${r.classe}`}>
      <r.Icon className="size-3.5" aria-hidden />
      {children ?? r.texto}
    </span>
  );
}

const ordem: Exclude<Nivel, 'outro'>[] = ['conteiner', 'desenho', 'documento', 'bloqueado', 'real'];

/** Contagem de specs por estágio, com a barra proporcional. A linha "real" aparece sempre, mesmo zerada. */
export function PainelNiveis() {
  const total = Object.values(niveis).reduce((a, b) => a + b, 0);
  return (
    <div className="not-prose border-fd-border bg-fd-card my-6 rounded-2xl border p-5">
      <p className="text-fd-muted-foreground text-sm">
        {total} partes do projeto no ROADMAP{dados.geradoDe.dataRoadmap ? ` de ${dados.geradoDe.dataRoadmap}` : ''}, por estágio de prova.
      </p>
      <ul className="mt-4 space-y-3">
        {ordem.map((k) => {
          const r = ROTULOS[k];
          const n = niveis[k] ?? 0;
          return (
            <li key={k} className="grid grid-cols-[1fr_auto] items-center gap-x-4 gap-y-1">
              <span className="flex items-center gap-2 text-sm font-medium">
                <r.Icon className="text-fd-primary size-4" aria-hidden />
                {r.texto}
              </span>
              <strong className="text-sm tabular-nums">{n}</strong>
              <span className="bg-fd-border col-span-2 h-2 overflow-hidden rounded-full" aria-hidden>
                <span className="bg-estacao dark:bg-fd-primary block h-full rounded-full" style={{ width: `${total ? (n / total) * 100 : 0}%` }} />
              </span>
            </li>
          );
        })}
      </ul>
    </div>
  );
}
