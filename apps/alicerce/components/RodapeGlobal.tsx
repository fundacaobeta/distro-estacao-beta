'use client';

import { usePathname } from 'next/navigation';
import { SiteFooter } from '@/components/SiteFooter';

/** Rodapé das páginas fora da documentação técnica. Em /tecnico o rodapé vem do layout da documentação. */
export function RodapeGlobal() {
  const caminho = usePathname() ?? '';
  if (caminho === '/tecnico' || caminho.startsWith('/tecnico/')) return null;
  return <SiteFooter />;
}
