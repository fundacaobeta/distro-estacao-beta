import type { ReactNode } from 'react';
import Link from 'next/link';
import { ArrowUpRight, icons } from 'lucide-react';

type CardGridProps = {
  children: ReactNode;
  /** Número de colunas em telas largas (2 ou 3) */
  cols?: 2 | 3;
};

type LinkCardProps = {
  href: string;
  title: string;
  /** Nome de um ícone do lucide-react, ex.: "BookOpen" */
  icon?: keyof typeof icons;
  /** Rótulo pequeno acima do título */
  eyebrow?: string;
  children?: ReactNode;
};

export function CardGrid({ children, cols = 2 }: CardGridProps) {
  return <div className={`not-prose my-6 grid gap-3 ${cols === 3 ? 'sm:grid-cols-2 lg:grid-cols-3' : 'sm:grid-cols-2'}`}>{children}</div>;
}

export function LinkCard({ href, title, icon, eyebrow, children }: LinkCardProps) {
  const Icon = icon ? icons[icon] : undefined;

  return (
    <Link href={href} className="group border-fd-border bg-fd-card hover:border-estacao/50 block rounded-xl border p-5 transition-colors">
      {Icon ? (
        <span className="bg-estacao/10 text-fd-primary mb-4 flex size-9 items-center justify-center rounded-lg">
          <Icon className="size-4.5" aria-hidden />
        </span>
      ) : null}
      {eyebrow ? <span className="text-fd-muted-foreground mb-1 block text-xs font-semibold tracking-wider uppercase">{eyebrow}</span> : null}
      <span className="text-fd-foreground inline-flex items-center gap-1.5 text-sm font-semibold">
        {title}
        <ArrowUpRight className="size-3.5 opacity-0 transition-opacity group-hover:opacity-100 group-focus-visible:opacity-100" aria-hidden />
      </span>
      {children ? <span className="text-fd-muted-foreground mt-1.5 block text-sm leading-6">{children}</span> : null}
    </Link>
  );
}
