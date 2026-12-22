import type { ReactNode } from 'react';
import { DocsLayout } from 'fumadocs-ui/layouts/docs';
import { source } from '@/lib/source';
import { baseOptions } from '@/lib/layout.shared';
import { BarraProduto } from '@/components/BarraProduto';

export default function Layout({ children }: { children: ReactNode }) {
  return (
    <>
      <BarraProduto />
      <DocsLayout {...baseOptions()} links={[]} tree={source.pageTree} sidebar={{ defaultOpenLevel: 0, tabs: false }}>
        {children}
      </DocsLayout>
    </>
  );
}
