'use client';

import { usePathname } from 'next/navigation';
import { SiteFooter } from '@/components/SiteFooter';

/** Rodapé das páginas fora da documentação técnica. Em /docs o rodapé vem do layout da documentação. */
export function RodapeGlobal() {
  const caminho = usePathname() ?? '';
  if (caminho === '/docs' || caminho.startsWith('/docs/')) return null;
  return <SiteFooter />;
}
