import Link from 'next/link';
import menu from '@/lib/menu.json';
import { NOME } from '@/lib/site';

/** Barra superior das páginas de documentação: o menu do produto e a Documentação em destaque. Rola na horizontal no celular. */
export function BarraProduto() {
  return (
    <nav aria-label="Menu do produto" className="border-fd-border bg-fd-background relative z-20 border-b">
      <div className="mx-auto flex max-w-[1400px] items-center gap-5 px-4 py-2 text-sm">
        <Link href="/" className="font-heading shrink-0 font-semibold">{NOME}</Link>
        <ul className="flex min-w-0 flex-1 items-center gap-4 overflow-x-auto whitespace-nowrap">
          {menu.filter((m) => m.url !== '/docs').map((m) => (
            <li key={m.url}>
              <Link href={m.url} className="text-fd-muted-foreground hover:text-fd-foreground">{m.curto}</Link>
            </li>
          ))}
        </ul>
        <Link href="/docs" className="bg-fd-primary text-fd-primary-foreground shrink-0 rounded-full px-3 py-1 font-semibold" aria-current="page">Documentação</Link>
      </div>
    </nav>
  );
}
