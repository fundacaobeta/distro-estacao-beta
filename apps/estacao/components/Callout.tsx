import type { ReactNode } from 'react';
import { Info, Lightbulb, ShieldCheck } from 'lucide-react';

type CalloutProps = {
  title?: string;
  type?: 'info' | 'practice' | 'governance';
  children: ReactNode;
};

const tone = {
  info: { label: 'Informação', rail: 'bg-estacao', border: 'border-estacao/25', surface: 'bg-estacao/5', text: 'text-fd-primary' },
  practice: { label: 'Dica prática', rail: 'bg-estacao', border: 'border-estacao/25', surface: 'bg-estacao/5', text: 'text-fd-primary' },
  governance: { label: 'Governança', rail: 'bg-[#6E6E73]', border: 'border-fd-border', surface: 'bg-fd-card', text: 'text-fd-muted-foreground' }
};

const icons = { info: Info, practice: Lightbulb, governance: ShieldCheck };

export function Callout({ title, type = 'info', children }: CalloutProps) {
  const Icon = icons[type];
  const t = tone[type];

  return (
    <aside className={`not-prose relative my-5 overflow-hidden rounded-xl border p-4 pl-5 ${t.border} ${t.surface}`}>
      <span className={`absolute inset-y-0 left-0 w-1 ${t.rail}`} aria-hidden />
      <div className="mb-2 flex items-center gap-2">
        <Icon className={`size-4 ${t.text}`} aria-hidden />
        <span className={`text-xs font-semibold tracking-wider uppercase ${t.text}`}>{title ?? t.label}</span>
      </div>
      <div className="text-fd-foreground/90 text-sm leading-6 [&_a]:underline [&_a]:underline-offset-4">{children}</div>
    </aside>
  );
}
