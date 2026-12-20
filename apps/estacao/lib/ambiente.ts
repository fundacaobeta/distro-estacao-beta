// Ambiente do site. Definido em build por NEXT_PUBLIC_AMBIENTE ("dev" por padrão) e NEXT_PUBLIC_SITE_URL.
// O endereço padrão é um marcador: o domínio real depende do dono (tarefa [humano] da spec).
export const SITE_URL = process.env.NEXT_PUBLIC_SITE_URL ?? 'https://estacao.exemplo.invalid';
export const AMBIENTE = process.env.NEXT_PUBLIC_AMBIENTE ?? 'dev';
export const EH_DEV = AMBIENTE === 'dev';
export const GITHUB = 'https://github.com/fundacaobeta/distro-estacao-beta';
