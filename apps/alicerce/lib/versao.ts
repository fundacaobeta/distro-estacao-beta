// A versão vem de lib/versao.json, que o sync gera a partir do arquivo VERSION da raiz do repositório
// (ou da constante VERSAO_PADRAO do sync, enquanto o arquivo não existir).
import bruto from './versao.json';

export const VERSAO: string = bruto.versao;
export const TEM_NOVIDADES: boolean = bruto.novidades;
