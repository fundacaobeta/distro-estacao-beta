import { createElement } from 'react';
import type { BaseLayoutProps } from 'fumadocs-ui/layouts/shared';
import { Github, icons } from 'lucide-react';
import menu from './menu.json';
import { GITHUB, NOME } from './site';

function Marca() {
  return (
    <svg width="26" height="26" viewBox="0 0 32 32" aria-hidden="true" focusable="false">
      <rect width="32" height="32" rx="7" className="fill-fd-primary" />
      <rect x="6" y="21" width="20" height="5" rx="1.2" className="fill-fd-primary-foreground" opacity="0.95" />
      <rect x="9" y="14" width="14" height="5" rx="1.2" className="fill-fd-primary-foreground" opacity="0.75" />
      <rect x="12" y="7" width="8" height="5" rx="1.2" className="fill-fd-primary-foreground" opacity="0.55" />
    </svg>
  );
}

/** O menu principal vem de lib/menu.json: páginas de produto e, por último, a Documentação (/docs). */
export function baseOptions(): BaseLayoutProps {
  return {
    nav: {
      title: (
        <span className="flex items-center gap-2.5">
          <Marca />
          <span className="font-heading text-[15px] font-semibold tracking-tight">{NOME}</span>
        </span>
      )
    },
    links: [
      ...menu.map((m) => ({
        text: m.curto,
        url: m.url,
        active: 'url' as const,
        icon: createElement(icons[m.icone as keyof typeof icons])
      })),
      // (a Documentação, em /docs, é o último item do menu e fica sempre visível no cabeçalho)
      { type: 'icon' as const, text: 'GitHub', label: 'GitHub', url: GITHUB, icon: <Github />, external: true }
    ]
  };
}
