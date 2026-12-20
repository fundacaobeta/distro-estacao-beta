import { notFound } from 'next/navigation';
import { fonteProduto } from '@/lib/produto';
import { componentesMdx } from '@/lib/mdx';

type Props = { params: Promise<{ pagina: string }> };

export const dynamicParams = false;

export function generateStaticParams() {
  return fonteProduto.getPages().map((p) => ({ pagina: p.slugs[0] }));
}

export async function generateMetadata(props: Props) {
  const { pagina } = await props.params;
  const page = fonteProduto.getPage([pagina]);
  if (!page) notFound();
  return {
    title: page.data.title,
    description: page.data.description,
    alternates: { canonical: `/${pagina}` },
    openGraph: { title: page.data.title, description: page.data.description, url: `/${pagina}`, type: 'article', locale: 'pt_BR' }
  };
}

export default async function PaginaProduto(props: Props) {
  const { pagina } = await props.params;
  const page = fonteProduto.getPage([pagina]);
  if (!page) notFound();
  const MDX = page.data.body;
  return (
    <main id="conteudo" tabIndex={-1} className="bg-fd-background text-fd-foreground outline-none">
      <header className="border-fd-border from-estacao/10 border-b bg-gradient-to-b to-transparent">
        <div className="mx-auto max-w-3xl px-6 pb-10 pt-12 md:pt-16">
          <p className="text-fd-primary text-sm font-semibold uppercase tracking-wider">Estação Beta</p>
          <h1 className="font-heading mt-2 text-4xl font-semibold tracking-tight md:text-5xl">{page.data.title}</h1>
          {page.data.description ? <p className="text-fd-muted-foreground mt-4 text-lg leading-8">{page.data.description}</p> : null}
        </div>
      </header>
      <article className="prose mx-auto max-w-3xl px-6 py-10 md:py-14 [&_h2]:mt-12 [&_h2]:text-2xl [&_p]:leading-8 [&_li]:leading-7">
        <MDX components={componentesMdx} />
      </article>
    </main>
  );
}
