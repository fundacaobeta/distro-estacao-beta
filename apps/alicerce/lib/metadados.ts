import type { Metadata } from 'next';
import { DESCRICAO, NOME, URL_BASE } from '@/lib/site';
import { temImagem } from '@/lib/imagens';

const IMAGEM = 'og-alicerce.png';

/** title, description e og:* de uma página. og:image, og:url e canonical só saem com NEXT_PUBLIC_SITE_URL válida (e a imagem, se o arquivo existir). */
export function metadadosDaPagina(p: { titulo?: string; descricao?: string; caminho: string; tipo?: 'website' | 'article' }): Metadata {
  const titulo = p.titulo?.trim() || undefined;
  const descricao = p.descricao?.trim() || DESCRICAO;
  const nome = titulo ?? NOME;
  return {
    ...(titulo ? { title: titulo } : {}),
    description: descricao,
    ...(URL_BASE ? { alternates: { canonical: p.caminho } } : {}),
    openGraph: {
      type: p.tipo ?? 'article',
      locale: 'pt_BR',
      siteName: NOME,
      title: nome,
      description: descricao,
      ...(URL_BASE ? { url: p.caminho } : {}),
      ...(URL_BASE && temImagem(IMAGEM) ? { images: [{ url: `/img/${IMAGEM}`, width: 1200, height: 630, alt: NOME }] } : {})
    }
  };
}
