import { notFound } from 'next/navigation';
import { HomeLayout } from 'fumadocs-ui/layouts/home';
import { DocsBody } from 'fumadocs-ui/page';
import { paginasProduto } from '@/lib/source';
import { baseOptions } from '@/lib/layout.shared';
import { componentesMdx } from '@/components/mdx';
import { FaixaEstagio } from '@/components/FaixaEstagio';

type PageProps = { params: Promise<{ slug: string }> };

export const dynamicParams = false;

export function generateStaticParams() {
  return paginasProduto.getPages().map((p) => ({ slug: p.slugs[0] }));
}

export async function generateMetadata(props: PageProps) {
  const { slug } = await props.params;
  const page = paginasProduto.getPage([slug]);
  if (!page) notFound();
  return {
    title: page.data.title,
    description: page.data.description,
    alternates: { canonical: `/${slug}` },
    openGraph: { title: page.data.title, description: page.data.description, url: `/${slug}`, type: 'article', locale: 'pt_BR' }
  };
}

export default async function PaginaProduto(props: PageProps) {
  const { slug } = await props.params;
  const page = paginasProduto.getPage([slug]);
  if (!page) notFound();
  const MDX = page.data.body;
  const secoes = page.data.toc.filter((t) => t.depth === 2);
  return (
    <HomeLayout {...baseOptions()}>
      <FaixaEstagio />
      <main id="conteudo" tabIndex={-1} className="bg-fd-background text-fd-foreground outline-none">
        <header className="border-fd-border from-fd-primary/10 border-b bg-gradient-to-b to-transparent">
          <div className="mx-auto max-w-3xl px-6 py-12 md:py-16">
            <h1 className="font-heading text-4xl font-semibold tracking-tight text-balance md:text-5xl">{page.data.title}</h1>
            {page.data.description ? <p className="text-fd-muted-foreground mt-4 text-lg leading-8 text-pretty">{page.data.description}</p> : null}
            {secoes.length >= 3 ? (
              <nav aria-label="Nesta página" className="mt-6">
                <ul className="flex flex-wrap gap-2">
                  {secoes.map((t) => (
                    <li key={t.url}>
                      <a href={t.url} className="border-fd-border bg-fd-card hover:border-fd-primary inline-block rounded-full border px-3 py-1 text-sm">{t.title}</a>
                    </li>
                  ))}
                </ul>
              </nav>
            ) : null}
          </div>
        </header>
        <article className="mx-auto max-w-3xl px-6 py-10 md:py-14">
          <DocsBody>
            <MDX components={componentesMdx} />
          </DocsBody>
        </article>
      </main>
    </HomeLayout>
  );
}
