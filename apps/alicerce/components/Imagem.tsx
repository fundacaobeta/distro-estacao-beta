import { temImagem } from '@/lib/imagens';

type Props = {
  /** Nome do arquivo em public/img, sem extensão (ex.: "hero-alicerce"). */
  nome: string;
  /** Descrição da ilustração. Vale também para o bloco de fallback. */
  alt: string;
  width: number;
  height: number;
  /** Imagem acima da dobra: carrega na hora. As demais são lazy. */
  prioridade?: boolean;
  className?: string;
};

/**
 * Ilustração do produto. Usa public/img/<nome>.webp quando o arquivo existe neste build; senão mostra um bloco da marca
 * (gradiente índigo com camadas). As ilustrações têm fundo transparente: sem borda, sombra de caixa nem cantos arredondados, sem ícone de imagem quebrada e sem quebrar o build.
 */
export function Imagem({ nome, alt, width, height, prioridade = false, className = '' }: Props) {
  const estilo = { aspectRatio: `${width} / ${height}` };
  if (temImagem(`${nome}.webp`)) {
    return (
      <div data-imagem="transparente" className={`relative isolate ${className}`}>
        {/* Halo índigo em CSS, atrás da ilustração: dá profundidade nos dois temas sem moldura. */}
        <div
          aria-hidden
          className="pointer-events-none absolute inset-[6%] -z-10 bg-[radial-gradient(closest-side,rgb(99_102_241/0.30),rgb(99_102_241/0.10)_55%,transparent)] blur-2xl"
        />
        {/* eslint-disable-next-line @next/next/no-img-element */}
        <img
          src={`/img/${nome}.webp`}
          alt={alt}
          width={width}
          height={height}
          loading={prioridade ? 'eager' : 'lazy'}
          decoding="async"
          style={estilo}
          className="h-auto w-full bg-transparent object-contain drop-shadow-[0_10px_18px_rgb(15_23_42/0.22)]"
        />
      </div>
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
          <stop offset="0" stopColor="#3730a3" />
          <stop offset="0.6" stopColor="#4f46e5" />
          <stop offset="1" stopColor="#a5b4fc" />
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
