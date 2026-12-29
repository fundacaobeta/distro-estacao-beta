import type { Metadata } from 'next';
import { metadadosDaPagina } from '@/lib/metadados';
import Link from 'next/link';
import type { ReactNode } from 'react';
import { GITHUB } from '@/lib/ambiente';

export const metadata: Metadata = metadadosDaPagina({
  titulo: 'Privacidade',
  descricao: 'O site da Estação Beta não coleta dados pessoais, não usa cookies e não carrega serviços de terceiros.',
  caminho: '/privacidade'
});

const H2 = ({ children }: { children: ReactNode }) => <h2 className="font-heading mt-8 text-xl font-semibold">{children}</h2>;
const P = ({ children }: { children: ReactNode }) => <p className="mt-2 text-sm leading-6">{children}</p>;

export default function PrivacidadePage() {
  return (
    <>
      <div id="conteudo" tabIndex={-1} className="bg-fd-background text-fd-foreground outline-none">
        <div className="mx-auto max-w-3xl px-6 py-10 md:py-14">
          <h1 className="font-heading text-3xl font-semibold tracking-tight md:text-4xl">Privacidade</h1>
          <P>Este site não coleta dados pessoais. Ele só mostra páginas de leitura.</P>

          <H2>O que o site não faz</H2>
          <ul className="mt-2 list-disc space-y-1 pl-5 text-sm leading-6">
            <li>Não pede cadastro, nome, e-mail nem qualquer formulário.</li>
            <li>Não grava cookies.</li>
            <li>Não usa ferramentas de análise, rastreamento, publicidade nem botões de redes sociais.</li>
            <li>Não carrega fontes, scripts nem imagens de servidores de terceiros. Tudo vem do próprio site.</li>
          </ul>

          <H2>O que fica no seu navegador</H2>
          <P>A escolha entre tema claro e escuro é guardada no próprio navegador (armazenamento local), só para lembrar a sua preferência. Ela não é enviada ao site.</P>

          <H2>A busca</H2>
          <P>A pesquisa nas páginas consulta o próprio site. O texto digitado não é guardado nem enviado a terceiros.</P>

          <H2>Hospedagem</H2>
          <P>Como qualquer site, o servidor que entrega as páginas recebe o endereço de rede (IP) de quem acessa durante a conexão. Este repositório não guarda nem lê esses registros. Quem hospeda o site é definido pelo dono do projeto.</P>

          <H2>Licença</H2>
          <P>
            O código deste site e do repositório está sob a licença{' '}
            <a className="underline underline-offset-4" href={`${GITHUB}/blob/main/LICENSE`}>MIT</a>. Os textos e as ilustrações, geradas por IA, estão sob{' '}
            <a className="underline underline-offset-4" href={`${GITHUB}/blob/main/LICENSE-CONTEUDO`}>CC BY 4.0</a>. Componentes de terceiros mantêm a própria licença.
          </P>

          <H2>Links para outros sites</H2>
          <P>Os links para o GitHub e para outros endereços levam a sites de terceiros, que têm as suas próprias regras de privacidade.</P>

          <P>
            Voltar ao <Link className="underline underline-offset-4" href="/">início</Link>.
          </P>
        </div>
      </div>
    </>
  );
}
