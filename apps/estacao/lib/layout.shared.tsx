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
  '/participar': <Users />
};

/** Menu principal: só páginas de produto. A documentação técnica fica em /tecnico, fora do menu. */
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
      ...menu.itens.map((i) => ({ text: i.texto, url: i.url, active: 'url' as const, icon: icones[i.url] })),
      { type: 'icon' as const, text: 'GitHub', label: 'GitHub', url: GITHUB, icon: <Github />, external: true }
    ]
  };
}

/** Layout da documentação técnica: sem o menu de produto, com volta ao site. */
export function opcoesTecnicas(): BaseLayoutProps {
  const b = baseOptions();
  return { ...b, links: [{ text: 'Voltar ao site', url: '/', icon: <BookOpen /> }] };
}
