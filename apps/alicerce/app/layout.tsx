import './global.css';
import type { ReactNode } from 'react';
import type { Metadata, Viewport } from 'next';
import { RootProvider } from 'fumadocs-ui/provider/next';
import { RodapeGlobal } from '@/components/RodapeGlobal';
import { temImagem } from '@/lib/imagens';
import { DESCRICAO, EH_DEV, NOME, SITE_URL } from '@/lib/site';

export const metadata: Metadata = {
  metadataBase: new URL(SITE_URL),
  title: { default: NOME, template: `%s | ${NOME}` },
  description: DESCRICAO,
  applicationName: NOME,
  alternates: { canonical: '/' },
  // A imagem de compartilhamento só entra na meta se o arquivo existir neste build
  openGraph: { type: 'website', locale: 'pt_BR', siteName: NOME, title: NOME, description: DESCRICAO, ...(temImagem('og-alicerce.png') ? { images: [{ url: '/img/og-alicerce.png', width: 1200, height: 630, alt: NOME }] } : {}) },
  robots: EH_DEV ? { index: false, follow: false } : { index: true, follow: true }
};

export const viewport: Viewport = {
  themeColor: [
    { media: '(prefers-color-scheme: light)', color: '#fafaff' },
    { media: '(prefers-color-scheme: dark)', color: '#0b0b0c' }
  ]
};

export default function Layout({ children }: { children: ReactNode }) {
  return (
    <html lang="pt-BR" suppressHydrationWarning>
      <body className="font-sans">
        <a href="#conteudo" className="skip-link">Pular para o conteúdo</a>
        <RootProvider
          search={{ enabled: true }}
          theme={{ defaultTheme: 'system', enableSystem: true }}
          i18n={{
            locale: 'pt',
            translations: {
              'Search(search trigger)': 'Pesquisar',
              'Search(search dialog)': 'Pesquisar',
              'No results found(search dialog)': 'Nenhum resultado encontrado',
              'On this page(table of contents)': 'Nesta página',
              'No Headings(table of contents)': 'Sem títulos',
              'Last updated on(page footer)': 'Atualizado em',
              'Choose a language(language switcher)': 'Escolher idioma',
              'Next Page(pagination)': 'Próxima página',
              'Previous Page(pagination)': 'Página anterior',
              'Toggle Theme(theme switcher)(aria-label)': 'Tema',
              'Edit on GitHub(edit page)': 'Editar no GitHub'
            }
          }}
        >
          {children}
          <RodapeGlobal />
        </RootProvider>
      </body>
    </html>
  );
}
