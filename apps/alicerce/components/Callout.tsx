import type { ReactNode } from 'react';
import { Info, Lightbulb, TriangleAlert } from 'lucide-react';

type CalloutProps = {
  title?: string;
  type?: 'info' | 'practice' | 'aviso';
  children: ReactNode;
};

const tom = {
  info: { rotulo: 'Informação', Icone: Info },
  practice: { rotulo: 'Dica prática', Icone: Lightbulb },
  aviso: { rotulo: 'Atenção', Icone: TriangleAlert }
};

export function Callout({ title, type = 'info', children }: CalloutProps) {
  const { rotulo, Icone } = tom[type];
  return (
    <aside className="not-prose border-fd-border bg-fd-card relative my-5 overflow-hidden rounded-xl border p-4 pl-5">
      <span className="bg-fd-primary absolute inset-y-0 left-0 w-1" aria-hidden />
      <div className="mb-2 flex items-center gap-2">
        <Icone className="text-fd-primary size-4" aria-hidden />
        <span className="text-fd-primary text-xs font-semibold tracking-wider uppercase">{title ?? rotulo}</span>
      </div>
      <div className="text-fd-foreground text-sm leading-6 [&_a]:underline [&_a]:underline-offset-4">{children}</div>
    </aside>
  );
}
