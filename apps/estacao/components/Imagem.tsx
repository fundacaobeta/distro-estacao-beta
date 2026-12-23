import { temImagem } from '@/lib/imagens';

type Props = {
  /** Nome do arquivo em public/img, sem extensão (ex.: "hero-estacao"). */
  nome: string;
  /** Descrição da ilustração. Vale também para o bloco de fallback. */
  alt: string;
  width: number;
  height: number;
  /** Imagem acima da dobra: carrega na hora. As demais são lazy. */
  prioridade?: boolean;
  className?: string;
  /** Halo da marca atrás da ilustração (CSS). Padrão: ligado. */
  halo?: boolean;
};

/**
 * Ilustração do produto (WebP com fundo transparente: sem caixa, borda ou sombra de retângulo; a profundidade vem do halo e do drop-shadow em CSS). Usa public/img/<nome>.webp quando o arquivo existe neste build; senão mostra um bloco da marca
 * (gradiente azul com camadas), sem ícone de imagem quebrada e sem quebrar o build.
 */
export function Imagem({ nome, alt, width, height, prioridade = false, className = '', halo = true }: Props) {
  const estilo = { aspectRatio: `${width} / ${height}` };
  if (temImagem(`${nome}.webp`)) {
    return (
      <span className={`imagem-moldura relative isolate block ${className}`} data-halo={halo ? 'sim' : 'nao'}>
        {halo ? <span className="imagem-halo" aria-hidden /> : null}
        {/* eslint-disable-next-line @next/next/no-img-element */}
        <img
          src={`/img/${nome}.webp`}
          alt={alt}
          width={width}
          height={height}
          loading={prioridade ? 'eager' : 'lazy'}
          decoding="async"
          style={estilo}
          className="imagem-ilustracao h-auto w-full object-contain"
        />
      </span>
    );
  }
  return (
    <svg
      role="img"
      aria-label={alt}
      data-fallback="imagem"
      viewBox={`0 0 ${width} ${height}`}
      width={width}
      height={height}
      style={estilo}
      className={`h-auto w-full rounded-2xl ${className}`}
    >
      <defs>
        <linearGradient id={`fundo-${nome}`} x1="0" y1="0" x2="1" y2="1">
          <stop offset="0" stopColor="#073f78" />
          <stop offset="0.6" stopColor="#0b5cad" />
          <stop offset="1" stopColor="#6cb4ff" />
        </linearGradient>
      </defs>
      <rect width={width} height={height} fill={`url(#fundo-${nome})`} />
      <g fill="#ffffff" transform={`translate(${width / 2} ${height / 2}) scale(${Math.min(width, height) / 400})`}>
        <rect x="-110" y="40" width="220" height="44" rx="10" opacity="0.9" />
        <rect x="-76" y="-18" width="152" height="44" rx="10" opacity="0.65" />
        <rect x="-42" y="-76" width="84" height="44" rx="10" opacity="0.4" />
      </g>
    </svg>
  );
}
