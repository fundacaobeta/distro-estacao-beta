import type { BaseLayoutProps } from 'fumadocs-ui/layouts/shared';
import { BookOpen, Download, Github, Scale, Users } from 'lucide-react';
import { GITHUB } from './ambiente';

export function baseOptions(): BaseLayoutProps {
  return {
    nav: {
      title: (
        <div className="flex items-center gap-2.5">
          {/* eslint-disable-next-line @next/next/no-img-element */}
          <img src="/icon.svg" alt="" width={24} height={24} />
          <span className="font-heading text-[15px] font-semibold tracking-tight">Estação Beta</span>
        </div>
      )
    },
    links: [
      { text: 'Documentação', url: '/docs', active: 'nested-url', icon: <BookOpen /> },
      { text: 'Decisões', url: '/docs/decisoes', active: 'nested-url', icon: <Scale /> },
      { text: 'Baixar', url: '/docs/baixar', icon: <Download /> },
      { text: 'Contribuir', url: '/docs/contribuir', icon: <Users /> },
      { type: 'icon' as const, text: 'GitHub', label: 'GitHub', url: GITHUB, icon: <Github />, external: true }
    ]
  };
}
