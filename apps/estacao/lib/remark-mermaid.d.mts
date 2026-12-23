import type { Root } from 'mdast';

/** Troca blocos ```mermaid por <Mermaid chart="..." />. */
export default function remarkMermaid(): (arvore: Root) => void;
