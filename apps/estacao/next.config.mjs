import { createMDX } from 'fumadocs-mdx/next';

const withMDX = createMDX();

/** @type {import('next').NextConfig} */
const nextConfig = {
  reactStrictMode: true,
  // Next 16.5 gera um AGENTS.md ao rodar o dev; o repositório já tem o seu.
  agentRules: false,
  experimental: { agentUpgrade: false },
  images: { unoptimized: true }
};

export default withMDX(nextConfig);
