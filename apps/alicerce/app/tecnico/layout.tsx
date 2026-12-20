import type { ReactNode } from 'react';
import { DocsLayout } from 'fumadocs-ui/layouts/docs';
import { source } from '@/lib/source';
import { baseOptions } from '@/lib/layout.shared';
import { SidebarTreeItem } from '@/components/SidebarTreeItem';
import { SiteFooter } from '@/components/SiteFooter';

export default function Layout({ children }: { children: ReactNode }) {
  return (
    <>
      <DocsLayout {...baseOptions()} links={[]} tree={source.pageTree} sidebar={{ defaultOpenLevel: 0, tabs: false, components: { Item: SidebarTreeItem } }}>
        {children}
      </DocsLayout>
      {/* Fora do DocsLayout: ali dentro o fumadocs 16 usa uma grade e o rodapé iria para o topo */}
      <SiteFooter />
    </>
  );
}
