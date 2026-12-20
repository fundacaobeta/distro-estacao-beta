import bruto from './alicerce-data.json';

export type Nivel = 'documento' | 'conteiner' | 'maquina-real' | 'bloqueado' | 'outro';

export type PaginaGerada = {
  tipo: 'spec' | 'plano' | 'tarefas' | 'adr' | 'estudo';
  dominio: string;
  id?: string;
  fonte: string;
  nivel?: Nivel | null;
  estado?: string | null;
  status?: string;
  classe?: 'aceito' | 'aceito-delegado' | 'proposto' | 'substituido' | 'outro';
  data?: string;
};

export type Dados = {
  versao: string;
  github: string;
  roadmap: {
    fonte: string;
    data: string;
    resumo: string;
    contagem: Record<Nivel, number>;
    specs: { id: string; dominio: string; titulo: string; onda: string; nivel: Nivel; estado: string; rota: string }[];
  };
  niveis: Record<Nivel, string>;
  portes: { id: string; texto: string }[];
  dominios: { id: string; titulo: string; icon: string; specs: number }[];
  specs: { id: string; dominio: string; feature: string; titulo: string; rota: string; nivel: Nivel | null; estado: string | null }[];
  estudos: { dominio: string; titulo: string; fonte: string; rota: string }[];
  adrs: { dominio: string; slug: string; titulo: string; data: string; status: string; classe: string; rota: string }[];
  paginas: Record<string, PaginaGerada>;
};

export const dados = bruto as unknown as Dados;
