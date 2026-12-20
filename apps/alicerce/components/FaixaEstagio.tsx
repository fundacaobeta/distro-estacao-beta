import Link from 'next/link';
import { FlaskConical } from 'lucide-react';
import { VERSAO } from '@/lib/versao';

/** Faixa de estágio, sempre visível nas páginas de produto. O texto é fixo porque o ROADMAP não tem nenhuma spec provada em máquina real. */
export function FaixaEstagio() {
  return (
    <div className="border-fd-border bg-fd-card border-b">
      <p className="mx-auto flex max-w-6xl flex-wrap items-center gap-x-3 gap-y-1 px-6 py-2.5 text-sm">
        <FlaskConical className="text-fd-primary size-4 shrink-0" aria-hidden />
        <strong>Versão {VERSAO}</strong>
        <span className="text-fd-muted-foreground">Protótipo testado em contêiner, ainda sem máquina real.</span>
        <Link className="text-fd-primary underline underline-offset-4" href="/estado">Ver o estado e o roteiro</Link>
      </p>
    </div>
  );
}
