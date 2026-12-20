import { createElement } from 'react';
import { loader } from 'fumadocs-core/source';
import { icons } from 'lucide-react';
import { docs, produto } from '../.source/server';

const icon = (nome?: string) => {
  if (nome && nome in icons) return createElement(icons[nome as keyof typeof icons]);
};

/** Documentação técnica (specs, planos, ADRs, estudos), em /tecnico. */
export const source = loader({ baseUrl: '/tecnico', source: docs.toFumadocsSource(), icon });

/** Páginas de produto, escritas à mão em conteudo-manual/produto, na raiz do site. */
export const paginasProduto = loader({ baseUrl: '/', source: produto.toFumadocsSource(), icon });
