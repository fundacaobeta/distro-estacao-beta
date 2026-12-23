import defaultMdxComponents from 'fumadocs-ui/mdx';
import { Tabela } from '@/components/Tabela';
import { Mermaid } from '@/components/Mermaid';
import { Callout } from '@/components/Callout';
import { CardGrid, LinkCard } from '@/components/LinkCard';
import { Imagem } from '@/components/Imagem';
import { Selo, PainelNiveis } from '@/components/Selo';
import { CartoesEdicoes, LinhaDoTempo, Passo, Passos, Pergunta } from '@/components/Produto';
import { DiagramaDegraus, DiagramaEdicoes, DiagramaInstalacao, DiagramaPendrive, DiagramaTravas, DiagramaVisaoGeral } from '@/components/Ilustracoes';

export const componentesMdx = {
  ...defaultMdxComponents,
  table: Tabela, Mermaid, Callout, Imagem, CardGrid, LinkCard, Selo, PainelNiveis, CartoesEdicoes, LinhaDoTempo, Passo, Passos, Pergunta,
  DiagramaDegraus, DiagramaEdicoes, DiagramaInstalacao, DiagramaPendrive, DiagramaTravas, DiagramaVisaoGeral
};
