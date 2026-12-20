import type { ReactNode } from 'react';
import { DocsLayout } from 'fumadocs-ui/layouts/docs';
import { source } from '@/lib/source';
import { opcoesTecnicas } from '@/lib/layout.shared';

export default function Layout({ children }: { children: ReactNode }) {
  return (
    <DocsLayout {...opcoesTecnicas()} tree={source.pageTree} sidebar={{ defaultOpenLevel: 0, tabs: false }}>
      {children}
    </DocsLayout>
  );
}
