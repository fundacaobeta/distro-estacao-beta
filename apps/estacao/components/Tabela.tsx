import type { ComponentProps, ReactElement, ReactNode } from 'react';
import { isValidElement } from 'react';

/** Texto simples de um trecho JSX (para nomear a região pela linha de cabeçalho). */
function texto(no: ReactNode): string {
  if (no == null || typeof no === 'boolean') return '';
  if (typeof no === 'string' || typeof no === 'number') return String(no);
  if (Array.isArray(no)) return no.map(texto).join(' ');
  if (isValidElement(no)) return texto((no as ReactElement<{ children?: ReactNode }>).props.children);
  return '';
}

function cabecalho(no: ReactNode): string {
  const itens = Array.isArray(no) ? no : [no];
  for (const i of itens) {
    if (isValidElement(i) && i.type === 'thead') return texto((i.props as { children?: ReactNode }).children).replace(/\s+/g, ' ').trim();
  }
  return '';
}

/** Tabela do MDX numa região rolável com foco por teclado e nome acessível. */
export function Tabela(props: ComponentProps<'table'>) {
  const cab = cabecalho(props.children);
  const nome = cab ? `Tabela: ${cab.slice(0, 80)}` : 'Tabela';
  return (
    <div role="region" aria-label={nome} tabIndex={0} className="relative prose-no-margin my-6 overflow-auto">
      <table {...props} />
    </div>
  );
}
