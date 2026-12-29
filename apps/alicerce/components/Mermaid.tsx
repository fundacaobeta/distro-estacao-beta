'use client';

import { useEffect, useId, useState } from 'react';
import { svgDecorativo } from '@/lib/svg-mermaid.mjs';

// Diagrama Mermaid desenhado no navegador. A biblioteca é importada só quando a página tem diagrama,
// vem do próprio site (sem CDN) e não faz requisição externa.

type Estado = { tipo: 'carregando' } | { tipo: 'pronto'; svg: string; largura: number } | { tipo: 'erro' };

const FONTE = "system-ui, -apple-system, 'Segoe UI', Roboto, 'Helvetica Neue', Arial, sans-serif";

const TEMAS = {
  claro: {
    background: '#ffffff',
    primaryColor: '#eef2ff',
    primaryTextColor: '#1e1b4b',
    primaryBorderColor: '#3730a3',
    secondaryColor: '#e0e7ff',
    tertiaryColor: '#f8fafc',
    lineColor: '#4338ca',
    textColor: '#1e1b4b',
    noteBkgColor: '#fef9c3',
    noteTextColor: '#1e1b4b',
    actorBkg: '#eef2ff',
    actorBorder: '#3730a3',
    signalColor: '#4338ca',
    signalTextColor: '#1e1b4b'
  },
  escuro: {
    background: '#111113',
    primaryColor: '#1e1b4b',
    primaryTextColor: '#e0e7ff',
    primaryBorderColor: '#a5b4fc',
    secondaryColor: '#312e81',
    tertiaryColor: '#18181b',
    lineColor: '#a5b4fc',
    textColor: '#e0e7ff',
    noteBkgColor: '#3f3a1c',
    noteTextColor: '#e0e7ff',
    actorBkg: '#1e1b4b',
    actorBorder: '#a5b4fc',
    signalColor: '#a5b4fc',
    signalTextColor: '#e0e7ff'
  }
} as const;

// Desenha um diagrama por vez: o Mermaid usa estado global.
let fila: Promise<unknown> = Promise.resolve();

async function desenha(id: string, chart: string, escuro: boolean) {
  const mermaid = (await import('mermaid')).default;
  mermaid.initialize({
    startOnLoad: false,
    securityLevel: 'strict',
    theme: 'base',
    fontFamily: FONTE,
    themeVariables: { fontFamily: FONTE, ...(escuro ? TEMAS.escuro : TEMAS.claro) },
    flowchart: { useMaxWidth: true },
    sequence: { useMaxWidth: true }
  });
  const { svg: bruto } = await mermaid.render(id, chart);
  const svg = svgDecorativo(bruto);
  const m = svg.match(/viewBox="[-\d.]+ [-\d.]+ ([\d.]+) [\d.]+"/);
  return { svg, largura: m ? Math.ceil(Number(m[1])) : 600 };
}

/** Título do diagrama: accTitle, depois "title" do frontmatter do Mermaid; vazio se não houver. */
export function tituloDoDiagrama(chart: string): string {
  const acc = chart.match(/^\s*accTitle\s*:\s*(.+)$/m);
  if (acc) return acc[1].trim();
  const t = chart.match(/^\s*title\s*:\s*(.+)$/m) ?? chart.match(/^\s*title\s+(.+)$/m);
  return t ? t[1].trim().replace(/^["']|["']$/g, '') : '';
}

function useTemaEscuro() {
  const [escuro, setEscuro] = useState(false);
  useEffect(() => {
    const raiz = document.documentElement;
    const ler = () => setEscuro(raiz.classList.contains('dark'));
    ler();
    const obs = new MutationObserver(ler);
    obs.observe(raiz, { attributes: true, attributeFilter: ['class'] });
    return () => obs.disconnect();
  }, []);
  return escuro;
}

export function Mermaid({ chart }: { chart: string }) {
  const id = 'mmd' + useId().replace(/[^a-zA-Z0-9]/g, '');
  const escuro = useTemaEscuro();
  const [estado, setEstado] = useState<Estado>({ tipo: 'carregando' });

  useEffect(() => {
    let vivo = true;
    const trabalho = fila.then(() => desenha(id, chart, escuro));
    fila = trabalho.catch(() => undefined);
    trabalho.then(
      ({ svg, largura }) => vivo && setEstado({ tipo: 'pronto', svg, largura }),
      () => vivo && setEstado({ tipo: 'erro' })
    );
    return () => {
      vivo = false;
    };
  }, [chart, escuro, id]);

  const titulo = tituloDoDiagrama(chart);
  const resumo = chart.replace(/\s+/g, ' ').trim().slice(0, 240);
  const rotulo = titulo ? `Diagrama: ${titulo}` : `Diagrama: ${resumo}`;

  const codigo = (
    <pre tabIndex={0} className="not-prose overflow-x-auto rounded-lg border border-fd-border bg-fd-card p-3 text-sm">
      <code>{chart}</code>
    </pre>
  );

  if (estado.tipo === 'erro') {
    return (
      <figure className="my-6">
        <p role="alert" className="mb-2 text-sm text-fd-muted-foreground">
          Não foi possível desenhar o diagrama. Segue o código-fonte dele.
        </p>
        {codigo}
      </figure>
    );
  }

  return (
    <figure className="my-6">
      <div tabIndex={0} role="region" aria-label={`${rotulo} (rolável)`} className="max-w-full overflow-x-auto rounded-lg border border-fd-border bg-fd-card p-3" data-mermaid={estado.tipo}>
        {estado.tipo === 'pronto' ? (
          <div
            role="img"
            aria-label={rotulo}
            className="mx-auto [&_svg]:h-auto [&_svg]:max-w-full"
            style={{ minWidth: Math.min(estado.largura, 560), maxWidth: estado.largura }}
            dangerouslySetInnerHTML={{ __html: estado.svg }}
          />
        ) : (
          <p role="status" aria-live="polite" className="py-6 text-center text-sm text-fd-muted-foreground">
            Carregando diagrama…
          </p>
        )}
        <noscript>
          <p className="text-sm">Diagrama indisponível sem JavaScript. Segue o código-fonte dele.</p>
          {codigo}
        </noscript>
      </div>
      <details className="mt-2 text-sm">
        <summary className="cursor-pointer text-fd-muted-foreground">Ver código</summary>
        {codigo}
      </details>
    </figure>
  );
}
