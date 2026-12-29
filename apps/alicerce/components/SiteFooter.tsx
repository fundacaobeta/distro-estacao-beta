import Link from 'next/link';
import { EH_DEV, GITHUB } from '@/lib/site';
import { VERSAO } from '@/lib/versao';
import menu from '@/lib/menu.json';

const ext = 'underline underline-offset-4 hover:text-fd-foreground';

export function SiteFooter() {
  return (
    <footer className="border-fd-border bg-fd-card text-fd-foreground relative z-10 border-t" aria-label="Rodapé">
      <div className="mx-auto max-w-6xl px-6 py-10 text-sm leading-6">
        <p className="font-heading text-base font-semibold">BETA Alicerce · versão {VERSAO}</p>
        <p className="mt-2 max-w-3xl font-medium">
          O BETA Alicerce é um projeto da Fundação Beta. Este site não é oficial de nenhum órgão público e não indica parceria nem apoio de órgão.
        </p>
        <p className="text-fd-muted-foreground mt-1 max-w-3xl">
          Betim é o ambiente de homologação do projeto. Nenhum resultado publicado aqui vem de máquina real: o nível de prova de cada item está em{' '}
          <Link className={ext} href="/estado">estado e roteiro</Link>.
        </p>
        <ul className="text-fd-muted-foreground mt-5 flex flex-wrap gap-x-6 gap-y-2">
          {menu.map((m) => (
            <li key={m.url}><Link className={ext} href={m.url}>{m.texto}</Link></li>
          ))}
        </ul>
        <ul className="text-fd-muted-foreground mt-3 flex flex-wrap gap-x-6 gap-y-2">
          <li><a className={ext} href={GITHUB}>GitHub</a></li>
          <li><Link className={ext} href="/privacidade">Privacidade</Link></li>
        </ul>
        <p className="text-fd-muted-foreground mt-4 text-xs">
          Licenças: código sob <a className={ext} href={`${GITHUB}/blob/main/LICENSE`}>MIT</a>; textos e ilustrações sob{' '}
          <a className={ext} href={`${GITHUB}/blob/main/LICENSE-CONTEUDO`}>CC BY 4.0</a>.
        </p>
        <p className="text-fd-muted-foreground mt-1 text-xs">O site não usa cookies, rastreamento nem serviços de terceiros em tempo de execução.</p>
      </div>
      {EH_DEV ? (
        <p className="border-fd-border bg-fd-background text-fd-muted-foreground border-t px-6 py-2 text-center text-xs" role="note">
          Ambiente de desenvolvimento. O site ainda não foi publicado e não é indexado por buscadores.
        </p>
      ) : null}
    </footer>
  );
}
