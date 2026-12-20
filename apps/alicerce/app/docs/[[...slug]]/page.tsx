import { notFound } from 'next/navigation';
import defaultMdxComponents from 'fumadocs-ui/mdx';
import { DocsBody, DocsDescription, DocsPage, DocsTitle } from 'fumadocs-ui/page';
import { source } from '@/lib/source';
import { Callout } from '@/components/Callout';
import { CardGrid, LinkCard } from '@/components/LinkCard';
import { DiagramaArquitetura } from '@/components/DiagramaArquitetura';
import { EtiquetaDePagina } from '@/components/EtiquetaDePagina';

type PageProps = { params: Promise<{ slug?: string[] }> };

export default async function Page(props: PageProps) {
  const params = await props.params;
  const page = source.getPage(params.slug);
  if (!page) notFound();

  const MDX = page.data.body;

  return (
    <DocsPage toc={page.data.toc} full={page.data.full}>
      <div id="conteudo" tabIndex={-1}>
        <DocsTitle>{page.data.title}</DocsTitle>
        <DocsDescription>{page.data.description}</DocsDescription>
      </div>
      <EtiquetaDePagina rota={page.url} />
      <DocsBody>
        <MDX
          components={{
            ...defaultMdxComponents,
            Callout,
            CardGrid,
            LinkCard,
            DiagramaArquitetura,
            // eslint-disable-next-line @next/next/no-img-element
            img: (props: React.ImgHTMLAttributes<HTMLImageElement>) => <img loading="lazy" {...props} alt={props.alt ?? ''} />
          }}
        />
      </DocsBody>
    </DocsPage>
  );
}

export function generateStaticParams() {
  return source.generateParams();
}

export async function generateMetadata(props: PageProps) {
  const params = await props.params;
  const page = source.getPage(params.slug);
  if (!page) notFound();
  const url = `/docs${params.slug?.length ? `/${params.slug.join('/')}` : ''}`;
  return {
    title: page.data.title,
    description: page.data.description,
    alternates: { canonical: url },
    openGraph: { title: page.data.title, description: page.data.description, url, type: 'article', locale: 'pt_BR' }
  };
}
