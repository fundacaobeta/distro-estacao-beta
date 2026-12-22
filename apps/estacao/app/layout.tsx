import './global.css';
import type { ReactNode } from 'react';
import type { Metadata, Viewport } from 'next';
import { RootProvider } from 'fumadocs-ui/provider/next';
import { SiteFooter } from '@/components/SiteFooter';
import { EH_DEV, SITE_URL } from '@/lib/ambiente';
import { temImagem } from '@/lib/imagens';

const DESCRICAO =
  'Estação Beta: distribuição Linux aberta da Fundação Beta para computadores do setor público. Edições, instalador, segurança, convivência com Windows e o estado de cada parte, com o nível de prova.';

export const metadata: Metadata = {
  metadataBase: new URL(SITE_URL),
  title: { default: 'Estação Beta', template: '%s | Estação Beta' },
  description: DESCRICAO,
  applicationName: 'Estação Beta',
  alternates: { canonical: '/' },
  openGraph: { type: 'website', locale: 'pt_BR', siteName: 'Estação Beta', title: 'Estação Beta', description: DESCRICAO, ...(temImagem('og-estacao.png') ? { images: [{ url: '/img/og-estacao.png', width: 1200, height: 630, alt: 'Estação Beta' }] } : {}) },
  robots: EH_DEV ? { index: false, follow: false } : { index: true, follow: true }
};

export const viewport: Viewport = {
  themeColor: [
    { media: '(prefers-color-scheme: light)', color: '#fafafa' },
    { media: '(prefers-color-scheme: dark)', color: '#0b0d10' }
  ]
};

export default function Layout({ children }: { children: ReactNode }) {
  return (
    <html lang="pt-BR" suppressHydrationWarning>
      <body className="font-sans">
        <a href="#conteudo" className="skip-link">Pular para o conteúdo</a>
        <RootProvider
          search={{ enabled: true }}
          theme={{ defaultTheme: 'light', enableSystem: false }}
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
          <SiteFooter />
        </RootProvider>
      </body>
    </html>
  );
}
