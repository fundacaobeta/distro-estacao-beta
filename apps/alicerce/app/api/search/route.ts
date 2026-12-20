import { createFromSource } from 'fumadocs-core/search/server';
import { source } from '@/lib/source';

// A busca roda no próprio servidor do site, sobre o conteúdo gerado. Nada sai para terceiros.
export const { GET } = createFromSource(source);
