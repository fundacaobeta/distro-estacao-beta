import type { ReactNode } from 'react';
import { DocsLayout } from 'fumadocs-ui/layouts/docs';
import { source } from '@/lib/source';
import { baseOptions } from '@/lib/layout.shared';
import { SidebarTreeItem } from '@/components/SidebarTreeItem';
import { BarraProduto } from '@/components/BarraProduto';
import { SiteFooter } from '@/components/SiteFooter';

export default function Layout({ children }: { children: ReactNode }) {
  return (
    <>
      <BarraProduto />
      <DocsLayout {...baseOptions()} links={[]} tree={source.pageTree} sidebar={{ defaultOpenLevel: 0, components: { Item: SidebarTreeItem } }}>
        {children}
      </DocsLayout>
      {/* Fora do DocsLayout: ali dentro o fumadocs 16 usa uma grade e o rodapé iria para o topo */}
      <SiteFooter />
    </>
  );
}
