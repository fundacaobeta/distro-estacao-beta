import { existsSync, readFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { createMDX } from 'fumadocs-mdx/next';

const withMDX = createMDX();
const AQUI = dirname(fileURLToPath(import.meta.url));

/** Caminhos antigos de /tecnico que mudaram de lugar em /docs (lib/redirecionamentos.json é gerado pelo sync). */
function redirecionamentos() {
  const arq = join(AQUI, 'lib', 'redirecionamentos.json');
  const mapa = existsSync(arq) ? JSON.parse(readFileSync(arq, 'utf8')) : {};
  return [
    ...Object.entries(mapa).map(([source, destination]) => ({ source, destination, permanent: true })),
    // qualquer outro endereço antigo cai na documentação
    { source: '/tecnico/:resto*', destination: '/docs', permanent: true }
  ];
}

/** @type {import('next').NextConfig} */
const nextConfig = {
  reactStrictMode: true,
  // Next 16.5 gera um AGENTS.md ao rodar o dev; o repositório já tem o seu.
  agentRules: false,
  experimental: { agentUpgrade: false },
  // O app é independente: a raiz de rastreamento é a própria pasta.
  outputFileTracingRoot: AQUI,
  images: { unoptimized: true },
  async redirects() {
    return redirecionamentos();
  }
};

export default withMDX(nextConfig);
