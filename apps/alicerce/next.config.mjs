import { dirname } from 'node:path';
import { fileURLToPath } from 'node:url';
import { createMDX } from 'fumadocs-mdx/next';

const withMDX = createMDX();

/** Caminhos antigos de /tecnico que mudaram de lugar em /docs. O resto de /tecnico/* vai para /docs. */
export const REDIRECIONAMENTOS = [
  ['/tecnico/estado', '/docs/especificacoes/estado'],
  ['/tecnico/contribuir', '/docs/guias/contribuir'],
  ['/tecnico/inicio/baixar', '/docs/guias/baixar'],
  ['/tecnico/inicio/arquitetura', '/docs/conceitos/arquitetura'],
  ['/tecnico/inicio/pecas', '/docs/conceitos/pecas'],
  ['/tecnico/inicio/glossario', '/docs/conceitos/glossario'],
  ['/tecnico/inicio/:resto*', '/docs/comecar'],
  ['/tecnico/decisoes/:resto*', '/docs/especificacoes/decisoes/:resto*'],
  ['/tecnico/:dominio(identidade|gestao|servidores|seguranca)/estudos/:resto*', '/docs/estudos/:dominio/:resto*'],
  ['/tecnico/:dominio(identidade|gestao|servidores|seguranca)/:resto*', '/docs/especificacoes/:dominio/:resto*'],
  ['/tecnico', '/docs'],
  ['/tecnico/:resto*', '/docs']
];

/** @type {import('next').NextConfig} */
const nextConfig = {
  reactStrictMode: true,
  agentRules: false,
  experimental: { agentUpgrade: false },
  // O app é independente: a raiz de rastreamento é a própria pasta.
  outputFileTracingRoot: dirname(fileURLToPath(import.meta.url)),
  images: { unoptimized: true },
  async redirects() {
    return REDIRECIONAMENTOS.map(([source, destination]) => ({ source, destination, permanent: true }));
  }
};

export default withMDX(nextConfig);
