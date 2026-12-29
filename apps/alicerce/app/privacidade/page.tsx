import type { Metadata } from 'next';
import { metadadosDaPagina } from '@/lib/metadados';
import Link from 'next/link';
import type { ReactNode } from 'react';
import { HomeLayout } from 'fumadocs-ui/layouts/home';
import { baseOptions } from '@/lib/layout.shared';
import { GITHUB } from '@/lib/site';

export const metadata: Metadata = metadadosDaPagina({
  titulo: 'Privacidade',
  descricao: 'O site do BETA Alicerce não coleta dados, não usa cookies e não carrega serviços de terceiros.',
  caminho: '/privacidade'
});

const H2 = ({ children }: { children: ReactNode }) => <h2 className="font-heading mt-8 text-xl font-semibold">{children}</h2>;
const P = ({ children }: { children: ReactNode }) => <p className="mt-2 text-sm leading-6">{children}</p>;

export default function PrivacidadePage() {
  return (
    <HomeLayout {...baseOptions()}>
      <div id="conteudo" tabIndex={-1} className="bg-fd-background text-fd-foreground outline-none">
        <div className="mx-auto max-w-3xl px-6 py-10 md:py-14">
          <h1 className="font-heading text-3xl font-semibold tracking-tight md:text-4xl">Privacidade</h1>
          <P>Este site não coleta dados pessoais. Ele não tem formulário, conta de usuário nem área de login.</P>

          <H2>O que o site não faz</H2>
          <ul className="mt-2 list-disc space-y-1 pl-5 text-sm leading-6">
            <li>Não usa cookies. A escolha de tema claro ou escuro fica só no seu navegador, no armazenamento local, e não é enviada a ninguém.</li>
            <li>Não usa ferramenta de análise, de métricas de audiência nem de publicidade.</li>
            <li>Não carrega fontes, scripts, imagens nem vídeos de outros domínios. Tudo vem do próprio site.</li>
            <li>Não cruza informações sobre quem visita.</li>
          </ul>

          <H2>A busca</H2>
          <P>A caixa de pesquisa consulta o próprio site. O texto digitado vai ao servidor do site só para devolver os resultados, e não é guardado por esta aplicação.</P>

          <H2>Registros do provedor</H2>
          <P>
            Quem hospeda o site pode manter registros técnicos de acesso, como endereço IP e data, para operar e proteger o serviço. Esses registros
            ficam sob as regras do provedor de hospedagem e não passam por este projeto.
          </P>

          <H2>Licença</H2>
          <P>
            O código deste site e do repositório está sob a licença{' '}
            <a className="underline underline-offset-4" href={`${GITHUB}/blob/main/LICENSE`}>MIT</a>. Os textos e as ilustrações, geradas por IA, estão sob{' '}
            <a className="underline underline-offset-4" href={`${GITHUB}/blob/main/LICENSE-CONTEUDO`}>CC BY 4.0</a>. Componentes de terceiros mantêm a própria licença.
          </P>

          <H2>Links para outros sites</H2>
          <P>
            Algumas páginas apontam para o repositório no <a className="text-fd-primary underline underline-offset-4" href={GITHUB}>GitHub</a>. Ao abrir um desses links, você passa a seguir as regras do GitHub.
          </P>

          <H2>Dúvidas</H2>
          <P>
            Abra uma issue pública no repositório. Para falhas de segurança, siga o <a className="text-fd-primary underline underline-offset-4" href={`${GITHUB}/blob/main/SECURITY.md`}>SECURITY.md</a>.
            Volte ao <Link className="text-fd-primary underline underline-offset-4" href="/">início</Link>.
          </P>
        </div>
      </div>
    </HomeLayout>
  );
}
