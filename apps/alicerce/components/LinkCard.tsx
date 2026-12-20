import type { ReactNode } from 'react';
import Link from 'next/link';
import { ArrowUpRight, icons } from 'lucide-react';

export function CardGrid({ children, cols = 2 }: { children: ReactNode; cols?: 2 | 3 }) {
  return <div className={`not-prose my-6 grid gap-3 ${cols === 3 ? 'sm:grid-cols-2 lg:grid-cols-3' : 'sm:grid-cols-2'}`}>{children}</div>;
}

type LinkCardProps = { href: string; title: string; icon?: keyof typeof icons; eyebrow?: string; children?: ReactNode };

export function LinkCard({ href, title, icon, eyebrow, children }: LinkCardProps) {
  const Icone = icon ? icons[icon] : undefined;
  return (
    <Link href={href} className="group border-fd-border bg-fd-card hover:border-fd-primary block rounded-xl border p-5 transition-colors">
      {Icone ? (
        <span className="bg-fd-primary/10 text-fd-primary mb-4 flex size-9 items-center justify-center rounded-lg">
          <Icone className="size-5" aria-hidden />
        </span>
      ) : null}
      {eyebrow ? <span className="text-fd-muted-foreground mb-1 block text-xs font-semibold tracking-wider uppercase">{eyebrow}</span> : null}
      <span className="text-fd-foreground inline-flex items-center gap-1.5 text-sm font-semibold">
        {title}
        <ArrowUpRight className="size-3.5 opacity-60" aria-hidden />
      </span>
      {children ? <span className="text-fd-muted-foreground mt-1.5 block text-sm leading-6">{children}</span> : null}
    </Link>
  );
}
