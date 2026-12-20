// Dados fixos do site. O que muda por ambiente vem de variáveis públicas lidas no build.
export const NOME = 'BETA Alicerce';
export const SITE_URL = process.env.NEXT_PUBLIC_SITE_URL ?? 'https://alicerce.exemplo.invalid';
export const AMBIENTE = process.env.NEXT_PUBLIC_AMBIENTE ?? 'dev';
export const EH_DEV = AMBIENTE !== 'producao';
export const GITHUB = 'https://github.com/fundacaobeta/distro-estacao-beta';

export const DESCRICAO =
  'O BETA Alicerce reúne identidade, gestão, servidores e segurança ao redor da Estação Beta, a distro Linux da Fundação Beta para o setor público. Código aberto, custo zero de licença.';
