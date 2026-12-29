import Link from 'next/link';
import { EH_DEV, GITHUB } from '@/lib/ambiente';
import { dataRoadmap, nenhumReal } from '@/lib/dados';
import { VERSAO } from '@/lib/versao';

const ext = 'underline underline-offset-4 hover:text-fd-foreground';

/** Rodapé de todas as páginas. */
export function SiteFooter() {
  return (
    <footer className="border-fd-border bg-fd-card text-fd-foreground relative z-10 border-t" aria-label="Rodapé">
      <div className="mx-auto grid max-w-6xl gap-8 px-6 py-10 text-sm leading-6 md:grid-cols-[1.5fr_1fr_1fr]">
        <div>
          <p className="font-heading text-base font-semibold">Estação Beta <span className="text-fd-muted-foreground font-normal">versão {VERSAO}</span></p>
          <p className="text-fd-muted-foreground mt-2">
            Distribuição Linux aberta da Fundação Beta para o setor público. Este site não afirma parceria nem apoio de nenhum órgão.
          </p>
          <p className="text-fd-muted-foreground mt-2">
            {nenhumReal ? 'Nenhum resultado do repositório vem de máquina real. ' : ''}
            {dataRoadmap ? `Estado conforme o ROADMAP de ${dataRoadmap}.` : ''}
          </p>
        </div>
        <nav aria-label="Páginas do site">
          <p className="font-semibold">O site</p>
          <ul className="text-fd-muted-foreground mt-2 space-y-1">
            <li><Link className={ext} href="/produto">O produto</Link></li>
            <li><Link className={ext} href="/testar">Testar</Link></li>
            <li><Link className={ext} href="/estado">Estado e roteiro</Link></li>
            <li><Link className={ext} href="/participar">Participar</Link></li>
          </ul>
        </nav>
        <nav aria-label="Outros links">
          <p className="font-semibold">Mais</p>
          <ul className="text-fd-muted-foreground mt-2 space-y-1">
            <li><Link className={ext} href="/docs">Documentação</Link></li>
            <li><a className={ext} href={GITHUB}>GitHub</a></li>
            <li><Link className={ext} href="/privacidade">Privacidade</Link></li>
            <li><a className={ext} href="https://fundacaobeta.com.br">Fundação Beta</a></li>
          </ul>
        </nav>
      </div>
      <p className="border-fd-border text-fd-muted-foreground border-t px-6 pt-3 text-center text-xs">
        Licenças: código sob <a className={ext} href={`${GITHUB}/blob/main/LICENSE`}>MIT</a>; textos e ilustrações sob{' '}
        <a className={ext} href={`${GITHUB}/blob/main/LICENSE-CONTEUDO`}>CC BY 4.0</a>.
      </p>
      <p className="text-fd-muted-foreground px-6 py-3 text-center text-xs">O site não usa cookies, rastreamento nem serviços de terceiros.</p>
      {EH_DEV ? (
        <p className="border-fd-border bg-fd-background text-fd-muted-foreground border-t px-6 py-2 text-center text-xs" role="note">
          Ambiente de desenvolvimento. O conteúdo pode mudar.
        </p>
      ) : null}
    </footer>
  );
}
