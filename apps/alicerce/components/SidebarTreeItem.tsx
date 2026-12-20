'use client';

import type * as PageTree from 'fumadocs-core/page-tree';
import { SidebarItem, useFolderDepth } from 'fumadocs-ui/components/sidebar/base';

// Estilos do item da barra lateral do fumadocs-ui 16 (o SidebarItem exportado é só a base, sem estilo)
const BASE =
  'relative flex flex-row items-center gap-2 rounded-lg p-2 text-start text-fd-muted-foreground wrap-anywhere [&_svg]:size-4 [&_svg]:shrink-0 transition-colors hover:bg-fd-accent/50 hover:text-fd-accent-foreground/80 hover:transition-none data-[active=true]:bg-fd-primary/10 data-[active=true]:text-fd-primary data-[active=true]:hover:transition-colors';
const DESTAQUE =
  "data-[active=true]:before:content-[''] data-[active=true]:before:bg-fd-primary data-[active=true]:before:absolute data-[active=true]:before:w-px data-[active=true]:before:inset-y-2.5 data-[active=true]:before:inset-s-2.5";

export function SidebarTreeItem({ item }: { item: PageTree.Item }) {
  const depth = useFolderDepth();
  return (
    <SidebarItem
      href={item.url}
      external={item.external}
      icon={item.icon}
      className={depth >= 1 ? `${BASE} ${DESTAQUE}` : BASE}
      style={{ paddingInlineStart: `calc(${2 + 3 * depth} * var(--spacing))` }}
    >
      {item.name}
    </SidebarItem>
  );
}
