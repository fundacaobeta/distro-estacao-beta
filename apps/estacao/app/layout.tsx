import './global.css';
import type { ReactNode } from 'react';
import type { Metadata, Viewport } from 'next';
import { RootProvider } from 'fumadocs-ui/provider/next';
import { SiteFooter } from '@/components/SiteFooter';
import { EH_DEV, URL_BASE } from '@/lib/ambiente';
import { DESCRICAO, NOME, metadadosDaPagina } from '@/lib/metadados';

export const metadata: Metadata = {
  ...(URL_BASE ? { metadataBase: new URL(URL_BASE) } : {}),
  ...metadadosDaPagina({ caminho: '/', tipo: 'website', descricao: DESCRICAO }),
  title: { default: NOME, template: `%s | ${NOME}` },
  applicationName: NOME,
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
