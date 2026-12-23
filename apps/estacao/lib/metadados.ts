import type { Metadata } from 'next';
import { URL_BASE } from '@/lib/ambiente';
import { temImagem } from '@/lib/imagens';

export const NOME = 'Estação Beta';
export const DESCRICAO =
  'Estação Beta: distribuição Linux aberta da Fundação Beta para computadores do setor público. Edições, instalador, segurança, convivência com Windows e o estado de cada parte, com o nível de prova.';
const IMAGEM = 'og-estacao.png';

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
