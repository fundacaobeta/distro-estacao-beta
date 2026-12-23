'use client';

import { useEffect, useId, useRef, useState, useSyncExternalStore } from 'react';

/** Diagrama Mermaid desenhado no navegador. Sem CDN: a biblioteca vem do próprio build e só carrega quando a página tem diagrama. */

type Estado = { tipo: 'carregando' } | { tipo: 'pronto'; svg: string; largura: number } | { tipo: 'erro' };

const FONTE = 'system-ui, -apple-system, "Segoe UI", Roboto, "Helvetica Neue", Arial, sans-serif';

const TEMAS = {
  claro: {
    background: '#ffffff', primaryColor: '#e6f0fa', primaryTextColor: '#0f2a45', primaryBorderColor: '#0b5cad',
    secondaryColor: '#f0f5fa', tertiaryColor: '#ffffff', lineColor: '#0b5cad', textColor: '#1d1d1f',
    noteBkgColor: '#fff8e1', noteTextColor: '#1d1d1f', actorBkg: '#e6f0fa', actorBorder: '#0b5cad', actorTextColor: '#0f2a45',
    signalColor: '#0b5cad', signalTextColor: '#1d1d1f', clusterBkg: '#f4f8fc', clusterBorder: '#7aa7d3'
  },
  escuro: {
    background: '#14181d', primaryColor: '#12365c', primaryTextColor: '#e8f1fb', primaryBorderColor: '#6ab0ff',
    secondaryColor: '#1b2733', tertiaryColor: '#14181d', lineColor: '#6ab0ff', textColor: '#e8e8ea',
    noteBkgColor: '#3a3320', noteTextColor: '#f5ecc8', actorBkg: '#12365c', actorBorder: '#6ab0ff', actorTextColor: '#e8f1fb',
    signalColor: '#6ab0ff', signalTextColor: '#e8e8ea', clusterBkg: '#18222d', clusterBorder: '#3f6a96'
  }
} as const;

/** Nome acessível: accTitle, depois `title`, senão "Diagrama de <tipo>". */
export function rotuloDoDiagrama(chart: string): { rotulo: string; descricao?: string } {
  const acc = /^\s*accTitle\s*:\s*(.+)$/m.exec(chart)?.[1]?.trim();
  const titulo = /^\s*title\s*:\s*(.+)$/m.exec(chart)?.[1]?.trim();
  const descr = /^\s*accDescr\s*:\s*(.+)$/m.exec(chart)?.[1]?.trim();
  const primeira = chart.split('\n').map((l) => l.trim()).find((l) => l && !l.startsWith('%%') && l !== '---') ?? '';
  const tipo = /^(sequenceDiagram)/.test(primeira) ? 'sequência'
    : /^(flowchart|graph)\b/.test(primeira) ? 'fluxo'
    : /^stateDiagram/.test(primeira) ? 'estados'
    : /^gantt/.test(primeira) ? 'cronograma'
    : /^erDiagram/.test(primeira) ? 'entidades e relações'
    : /^classDiagram/.test(primeira) ? 'classes' : '';
  return { rotulo: acc || titulo || (tipo ? `Diagrama de ${tipo}` : 'Diagrama'), descricao: descr };
}

// Uma renderização por vez: o Mermaid guarda a configuração (tema) de forma global.
let fila: Promise<unknown> = Promise.resolve();

async function desenhar(id: string, chart: string, escuro: boolean) {
  const mermaid = (await import('mermaid')).default;
  mermaid.initialize({
    startOnLoad: false,
    securityLevel: 'strict',
    theme: 'base',
    themeVariables: { fontFamily: FONTE, ...(escuro ? TEMAS.escuro : TEMAS.claro) },
    fontFamily: FONTE,
    flowchart: { useMaxWidth: true },
    sequence: { useMaxWidth: true }
  });
  return mermaid.render(id, chart);
}

function ehEscuro() {
  return document.documentElement.classList.contains('dark');
}

function assinarTema(aviso: () => void) {
  const obs = new MutationObserver(aviso);
  obs.observe(document.documentElement, { attributes: true, attributeFilter: ['class'] });
  return () => obs.disconnect();
}

export function Mermaid({ chart }: { chart: string }) {
  const id = 'mmd-' + useId().replace(/[^a-zA-Z0-9]/g, '');
  const [estado, setEstado] = useState<Estado>({ tipo: 'carregando' });
  const geracao = useRef(0);
  const { rotulo, descricao } = rotuloDoDiagrama(chart);

  // Segue o tema do site (classe `dark` no <html>) e reage à troca.
  const escuro = useSyncExternalStore(assinarTema, ehEscuro, () => false);

  useEffect(() => {
    const minha = ++geracao.current;
    const trabalho = fila.then(() => desenhar(`${id}-${minha}`, chart, escuro)).then(
      ({ svg }) => {
        if (minha !== geracao.current) return;
        const vb = /viewBox="[-\d.]+ [-\d.]+ ([\d.]+) [\d.]+"/.exec(svg);
        setEstado({ tipo: 'pronto', svg, largura: vb ? Math.round(Number(vb[1])) : 0 });
      },
      () => {
        document.getElementById(`d${id}-${minha}`)?.remove();
        if (minha === geracao.current) setEstado({ tipo: 'erro' });
      }
    );
    fila = trabalho;
  }, [chart, escuro, id]);

  const codigo = (
    <pre tabIndex={0} className="overflow-x-auto rounded-lg border border-fd-border bg-fd-card p-3 text-xs"><code>{chart}</code></pre>
  );

  return (
    <figure data-mermaid className="not-prose my-6">
      {estado.tipo === 'carregando' && (
        <div role="status" className="rounded-lg border border-fd-border bg-fd-card p-4 text-sm text-fd-muted-foreground">
          Carregando diagrama…
        </div>
      )}
      {estado.tipo === 'pronto' && (
        <div
          tabIndex={0}
          role="region"
          aria-label={`${rotulo} (rolável)`}
          className="overflow-x-auto rounded-lg border border-fd-border bg-fd-card p-3 focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-fd-ring"
        >
          <div
            role="img"
            aria-label={rotulo}
            aria-describedby={descricao ? `${id}-d` : undefined}
            style={{ minWidth: estado.largura ? `min(${estado.largura}px, 640px)` : undefined }}
            className="[&_svg]:mx-auto [&_svg]:h-auto"
            dangerouslySetInnerHTML={{ __html: estado.svg }}
          />
          {descricao && <span id={`${id}-d`} className="sr-only">{descricao}</span>}
        </div>
      )}
      {estado.tipo === 'erro' && (
        <div role="alert">
          <p className="mb-2 text-sm text-fd-muted-foreground">Não foi possível desenhar o diagrama. O código-fonte está abaixo.</p>
          {codigo}
        </div>
      )}
      <noscript>
        <p className="mb-2 text-sm">O diagrama precisa de JavaScript. O código-fonte está abaixo.</p>
        {codigo}
      </noscript>
      {estado.tipo !== 'erro' && (
        <details className="mt-2 text-sm">
          <summary className="cursor-pointer text-fd-muted-foreground">Ver código</summary>
          <div className="mt-2">{codigo}</div>
        </details>
      )}
    </figure>
  );
}
