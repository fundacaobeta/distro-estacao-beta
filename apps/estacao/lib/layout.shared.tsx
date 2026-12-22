import type { BaseLayoutProps } from 'fumadocs-ui/layouts/shared';
import { BookOpen, Boxes, FlaskConical, Github, HelpCircle, Layers, MapPinned, ShieldCheck, Users } from 'lucide-react';
import type { ReactNode } from 'react';
import menu from './menu.json';
import { GITHUB } from './ambiente';

const icones: Record<string, ReactNode> = {
  '/produto': <BookOpen />,
  '/como-funciona': <Boxes />,
  '/edicoes': <Layers />,
  '/seguranca': <ShieldCheck />,
  '/testar': <FlaskConical />,
  '/estado': <MapPinned />,
  '/faq': <HelpCircle />,
  '/participar': <Users />,
  '/docs': <BookOpen />
};

/** Menu principal (lib/menu.json): páginas de produto e, por último, a Documentação (/docs). */
export function baseOptions(): BaseLayoutProps {
  return {
    nav: {
      title: (
        <div className="flex items-center gap-2.5">
          {/* eslint-disable-next-line @next/next/no-img-element */}
          <img src="/icon.svg" alt="" width={26} height={26} />
          <span className="font-heading text-[15px] font-semibold tracking-tight">Estação Beta</span>
        </div>
      )
    },
    links: [
      ...menu.itens.map((i) => ({ text: i.curto, url: i.url, active: 'url' as const, icon: icones[i.url] })),
      { type: 'icon' as const, text: 'GitHub', label: 'GitHub', url: GITHUB, icon: <Github />, external: true }
    ]
  };
}
