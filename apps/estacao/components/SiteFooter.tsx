import Link from 'next/link';
import { EH_DEV, GITHUB } from '@/lib/ambiente';
import { dataRoadmap, nenhumReal } from '@/lib/dados';

const ext = 'underline underline-offset-4 hover:text-fd-foreground';

/** Rodapé de todas as páginas. */
export function SiteFooter() {
  return (
    <footer className="border-fd-border bg-fd-card text-fd-foreground relative z-10 border-t" aria-label="Rodapé">
      <div className="mx-auto max-w-6xl px-6 py-8 text-sm leading-6">
        <p className="font-medium">
          Site da Estação Beta, distribuição Linux aberta da Fundação Beta para o setor público. O conteúdo é gerado do repositório e não afirma parceria nem apoio de nenhum órgão.
        </p>
        <p className="text-fd-muted-foreground mt-1">
          {nenhumReal ? 'Nenhum resultado do repositório vem de máquina real. ' : ''}
          {dataRoadmap ? `Estado conforme o ROADMAP de ${dataRoadmap}.` : ''}
        </p>
        <ul className="text-fd-muted-foreground mt-4 flex flex-wrap gap-x-6 gap-y-2">
          <li><a className={ext} href={GITHUB}>GitHub</a></li>
          <li><Link className={ext} href="/docs/estado-do-projeto">Estado do projeto</Link></li>
          <li><Link className={ext} href="/docs/baixar">Baixar</Link></li>
          <li><Link className={ext} href="/privacidade">Privacidade</Link></li>
          <li><a className={ext} href="https://fundacaobeta.com.br">Fundação Beta</a></li>
        </ul>
        <p className="text-fd-muted-foreground mt-4 text-xs">O site não usa cookies, rastreamento nem serviços de terceiros.</p>
      </div>
      {EH_DEV ? (
        <p className="border-fd-border bg-fd-background text-fd-muted-foreground border-t px-6 py-2 text-center text-xs" role="note">
          Ambiente de desenvolvimento. O conteúdo pode mudar.
        </p>
      ) : null}
    </footer>
  );
}
