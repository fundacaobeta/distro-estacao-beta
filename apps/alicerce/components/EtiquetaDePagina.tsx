import { ExternalLink, Gauge } from 'lucide-react';
import Link from 'next/link';
import { GITHUB } from '@/lib/site';
import { dados, type Nivel, type PaginaGerada } from '@/lib/dados';

const ROTULO_NIVEL: Record<Nivel, string> = {
  documento: 'Só documento',
  conteiner: 'Provado em contêiner',
  'maquina-real': 'Provado em máquina real',
  bloqueado: 'Bloqueado',
  outro: 'Ver o ROADMAP'
};

const ROTULO_STATUS: Record<string, string> = {
  aceito: 'Decisão do dono do produto',
  'aceito-delegado': 'Decisão delegada pelo dono ao coordenador, que pode revê-la',
  proposto: 'Proposta: ainda depende de confirmação ou de medição',
  substituido: 'Substituída por outra decisão',
  outro: 'Ver o status no texto'
};

/** Faixa no topo das páginas copiadas do repositório: nível de prova, status da ADR e o arquivo de origem. */
export function EtiquetaDePagina({ rota }: { rota: string }) {
  const p: PaginaGerada | undefined = dados.paginas[rota];
  if (!p) return null;
  const urlFonte = `${GITHUB}/blob/main/${p.fonte}`;
  const proposta = p.classe === 'proposto';
  return (
    <aside className="not-prose border-fd-border bg-fd-card mb-6 rounded-xl border p-4 text-sm leading-6" aria-label="Origem e nível de prova desta página">
      {p.tipo === 'adr' ? (
        <p>
          <strong className={proposta ? 'text-fd-foreground' : ''}>{proposta ? 'Proposta. ' : ''}Status: {p.status}.</strong>{' '}
          <span className="text-fd-muted-foreground">{ROTULO_STATUS[p.classe ?? 'outro']}.</span>
          {p.data ? <span className="text-fd-muted-foreground"> Data: {p.data}.</span> : null}
        </p>
      ) : null}
      {p.nivel ? (
        <p className="flex flex-wrap items-center gap-2">
          <Gauge className="text-fd-primary size-4" aria-hidden />
          <strong>Nível de prova: {ROTULO_NIVEL[p.nivel]}.</strong>
          <span className="text-fd-muted-foreground">
            Dado do ROADMAP de {dados.roadmap.data || 'data indisponível'}. Nada aqui foi provado em máquina real.{' '}
            <Link className="underline underline-offset-4" href="/docs/especificacoes/estado">Entenda os níveis</Link>.
          </span>
        </p>
      ) : null}
      {p.tipo === 'estudo' ? (
        <p className="text-fd-muted-foreground">
          Texto copiado do repositório, sem edição. Ele pode estar defasado em relação ao ROADMAP; para o estado de cada item vale o{' '}
          <Link className="underline underline-offset-4" href="/docs/especificacoes/estado">estado do projeto</Link>.
        </p>
      ) : null}
      <p className="text-fd-muted-foreground mt-1 flex flex-wrap items-center gap-1.5">
        Fonte:
        <a className="text-fd-primary inline-flex items-center gap-1 underline underline-offset-4" href={urlFonte}>
          <code>{p.fonte}</code>
          <ExternalLink className="size-3.5" aria-hidden />
        </a>
      </p>
    </aside>
  );
}
