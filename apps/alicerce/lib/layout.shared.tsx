import type { BaseLayoutProps } from 'fumadocs-ui/layouts/shared';
import { BookOpen, Github, Network, Gauge, Scale, GitPullRequest } from 'lucide-react';
import { GITHUB, NOME } from './site';

function Marca() {
  return (
    <svg width="24" height="24" viewBox="0 0 32 32" aria-hidden="true" focusable="false">
      <rect width="32" height="32" rx="7" className="fill-fd-primary" />
      <rect x="6" y="21" width="20" height="5" rx="1.2" className="fill-fd-primary-foreground" opacity="0.95" />
      <rect x="9" y="14" width="14" height="5" rx="1.2" className="fill-fd-primary-foreground" opacity="0.75" />
      <rect x="12" y="7" width="8" height="5" rx="1.2" className="fill-fd-primary-foreground" opacity="0.55" />
    </svg>
  );
}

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
      { text: 'Documentação', url: '/docs', active: 'nested-url', icon: <BookOpen /> },
      { text: 'Arquitetura', url: '/docs/inicio/arquitetura', icon: <Network /> },
      { text: 'Estado do projeto', url: '/docs/estado', icon: <Gauge /> },
      { text: 'Decisões', url: '/docs/decisoes', active: 'nested-url', icon: <Scale /> },
      { text: 'Contribuir', url: '/docs/contribuir', icon: <GitPullRequest /> },
      { type: 'icon' as const, text: 'GitHub', label: 'GitHub', url: GITHUB, icon: <Github />, external: true }
    ]
  };
}
