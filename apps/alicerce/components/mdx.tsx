import defaultMdxComponents from 'fumadocs-ui/mdx';
import { Callout } from '@/components/Callout';
import { CardGrid, LinkCard } from '@/components/LinkCard';
import { DiagramaArquitetura } from '@/components/DiagramaArquitetura';
import { Comandos, GradePecas, Passos, Peca, Pergunta } from '@/components/Blocos';
import { IlustracaoDefesas, IlustracaoEstagios, IlustracaoInicio, IlustracaoPortes } from '@/components/Ilustracoes';
import { Imagem } from '@/components/Imagem';
import { Mermaid } from '@/components/Mermaid';
import { Lastro, NivelEtiqueta } from '@/components/Lastro';

export const componentesMdx = {
  ...defaultMdxComponents,
  Callout,
  CardGrid,
  LinkCard,
  DiagramaArquitetura,
  Comandos,
  GradePecas,
  Passos,
  Peca,
  Pergunta,
  IlustracaoDefesas,
  IlustracaoEstagios,
  IlustracaoInicio,
  IlustracaoPortes,
  Imagem,
  Lastro,
  NivelEtiqueta,
  Mermaid,
  // eslint-disable-next-line @next/next/no-img-element
  img: (props: React.ImgHTMLAttributes<HTMLImageElement>) => <img loading="lazy" {...props} alt={props.alt ?? ''} />
};
