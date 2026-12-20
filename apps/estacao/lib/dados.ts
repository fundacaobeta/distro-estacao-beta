import dados from './dados.json';

// Dados gerados por scripts/sync-content.mjs (lib/dados.json não é versionado).
export type Nivel = 'documento' | 'desenho' | 'conteiner' | 'real' | 'bloqueado' | 'outro';

export const niveis = dados.niveis as Record<Nivel, number>;
export const dataRoadmap = dados.geradoDe.dataRoadmap as string | null;
export const nenhumReal = dados.nenhumResultadoDeMaquinaReal as boolean;
export const edicoes = dados.edicoes;
export const totalSpecs = Object.values(niveis).reduce((a, b) => a + b, 0);
export default dados;
