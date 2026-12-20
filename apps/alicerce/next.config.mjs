import { dirname } from 'node:path';
import { fileURLToPath } from 'node:url';
import { createMDX } from 'fumadocs-mdx/next';

const withMDX = createMDX();

/** @type {import('next').NextConfig} */
const nextConfig = {
  reactStrictMode: true,
  agentRules: false,
  experimental: { agentUpgrade: false },
  // O app é independente: a raiz de rastreamento é a própria pasta.
  outputFileTracingRoot: dirname(fileURLToPath(import.meta.url)),
  images: { unoptimized: true }
};

export default withMDX(nextConfig);
