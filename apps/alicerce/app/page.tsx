import Link from 'next/link';
import { HomeLayout } from 'fumadocs-ui/layouts/home';
import { ArrowRight, BookOpen, Check, ChevronDown, FlaskConical, GitBranch, GitPullRequest, MonitorCheck, PackageCheck, ShieldCheck, Server, FileCode2, X, type LucideIcon } from 'lucide-react';
import { baseOptions } from '@/lib/layout.shared';
import { dados } from '@/lib/dados';
import { VERSAO } from '@/lib/versao';
import { FaixaEstagio } from '@/components/FaixaEstagio';
import { IlustracaoEstagios } from '@/components/Ilustracoes';
import { Imagem } from '@/components/Imagem';

const confianca = [
  ['Versão', VERSAO, 'protótipo'],
  ['Nível de prova', 'Contêiner', 'nada em máquina real'],
  ['Código', 'Aberto', 'no GitHub'],
  ['Licença', 'Custo zero', 'só software livre']
];

const frentes: { id: string; titulo: string; texto: string; pontos: string[]; imagem: string; alt: string; href: string }[] = [
  {
    id: 'identidade',
    titulo: 'Um cadastro, um login',
    texto: 'O desenho prevê uma identidade única por prefeitura. Quem trabalha entra no computador e nos sistemas com a mesma conta, e quem sai perde o acesso de uma vez.',
    pontos: ['Samba AD e Keycloak, em contêiner nos laboratórios', 'Login da máquina continua sem rede, por um prazo definido pela prefeitura', 'Liga-se ao diretório que o órgão já tem'],
    imagem: 'identidade',
    alt: 'Ilustração: uma chave única abre a estação e os sistemas da prefeitura',
    href: '/como-funciona#entrar-no-computador-e-nos-sistemas'
  },
  {
    id: 'gestao',
    titulo: 'Máquinas à vista, sem vigiar pessoas',
    texto: 'O BETA Agente e o painel mostram inventário e saúde das máquinas. O contrato de telemetria recusa URL, título de página, e-mail e usuário.',
    pontos: ['Agente pequeno, escrito em Rust', 'Painel Fleet Free, de código aberto', 'A Fundação recebe só contagens agregadas'],
    imagem: 'gestao',
    alt: 'Ilustração: painel com a lista de máquinas e o estado de cada uma',
    href: '/como-funciona#acompanhar-as-máquinas'
  },
  {
    id: 'config',
    titulo: 'Configuração que se audita',
    texto: 'Cada prefeitura descreve tudo em um repositório Git. A estação aplica só pacote assinado e volta atrás se algo falhar.',
    pontos: ['Toda mudança tem autor, data e revisão', 'Assinatura com minisign', 'Volta ao estado anterior se a aplicação falhar'],
    imagem: 'configuracao-como-codigo',
    alt: 'Ilustração: repositório de configuração que gera um pacote assinado para as estações',
    href: '/como-funciona#configuração-como-código'
  }
];

const pecas: { titulo: string; texto: string; imagem: string; alt: string; Icon: LucideIcon; href: string }[] = [
  {
    titulo: 'Servidores de base',
    texto: 'Dokploy, e-mail e arquivos, em portes P, M e G. Cada peça é opcional.',
    imagem: 'servidores',
    alt: 'Ilustração: servidores de base da prefeitura em três portes',
    Icon: Server,
    href: '/pecas'
  },
  {
    titulo: 'Espaço de trabalho',
    texto: 'E-mail, agenda e arquivos ligáveis serviço a serviço. A prefeitura pode manter o que já usa.',
    imagem: 'workspace',
    alt: 'Ilustração: e-mail, agenda e arquivos reunidos em um espaço de trabalho',
    Icon: PackageCheck,
    href: '/pecas'
  },
  {
    titulo: 'Detecção e antivírus',
    texto: 'Cofre de senhas, DNS com filtro, detecção e antivírus nos pontos de passagem.',
    imagem: 'deteccao',
    alt: 'Ilustração: camadas de detecção e antivírus nos pontos de passagem',
    Icon: ShieldCheck,
    href: '/seguranca'
  }
];

const passos: { titulo: string; texto: string; Icon: LucideIcon }[] = [
  { titulo: 'Descreva em Git', texto: 'A prefeitura escreve a configuração no próprio repositório: contas, perfis, serviços e políticas.', Icon: GitBranch },
  { titulo: 'Aplique com assinatura', texto: 'Servidores e estações aplicam só pacotes assinados, e voltam atrás se a aplicação falhar.', Icon: FileCode2 },
  { titulo: 'Acompanhe a saúde', texto: 'O painel mostra inventário e estado das máquinas, sem coletar dado de pessoa.', Icon: MonitorCheck }
];

const antes = ['Contas espalhadas em cada sistema', 'Máquinas sem inventário', 'Servidores montados à mão, sem registro', 'Pouca visibilidade de segurança'];
const depois = ['Uma identidade por prefeitura', 'Inventário e saúde no painel', 'Configuração em Git, com histórico', 'Detecção e antivírus como peças opcionais'];

const publicos = [
  ['Gestor e secretário de administração', 'Entender o que o produto é, em que estágio está e o que ele não promete.', '/produto'],
  ['TI de prefeitura', 'Ver as peças, os portes e o que dá para testar hoje no laboratório.', '/pecas'],
  ['Escola e setores', 'O filtro de DNS tem um perfil mais restrito para a edição Escolar da Estação.', '/pecas'],
  ['Integrador', 'Achar os contratos (tenant, telemetria) e os módulos OpenTofu na documentação.', '/docs/referencia'],
  ['Comunidade', 'Rodar os laboratórios, ler as decisões e abrir issue ou pull request.', '/participar']
];

const perguntas: [string, string][] = [
  ['Já posso usar na minha prefeitura?', 'Ainda não. É um protótipo testado em contêiner, sem nenhuma peça provada em máquina real. O estado e roteiro diz, peça por peça, o que existe.'],
  ['Preciso adotar tudo?', 'Não. Cada peça é opcional e se liga ao que o órgão já usa, como o diretório ou o e-mail atuais.'],
  ['Quanto custa?', 'O projeto segue a regra de custo zero de licença. Este site não informa preço nem economia, porque nada disso foi medido.']
];

const botao = 'inline-flex items-center justify-center rounded-full px-7 py-3 text-sm font-semibold transition-all motion-safe:hover:-translate-y-0.5';
const cartao = 'border-fd-border bg-fd-card hover:border-fd-primary rounded-2xl border transition-all motion-safe:hover:-translate-y-0.5';

export default function HomePage() {
  const c = dados.roadmap.contagem;
  const total = dados.roadmap.specs.length;
  return (
    <HomeLayout {...baseOptions()}>
      <FaixaEstagio />
      <main id="conteudo" tabIndex={-1} className="bg-fd-background text-fd-foreground outline-none">
        <section className="border-fd-border from-fd-primary/15 border-b bg-gradient-to-b to-transparent">
          <div className="mx-auto grid max-w-6xl items-center gap-10 px-6 py-14 md:py-20 lg:grid-cols-[1fr_1fr]">
            <div>
              <p className="text-fd-primary mb-4 text-sm font-semibold tracking-wide uppercase">BETA Alicerce · Fundação Beta</p>
              <h1 className="font-heading mb-5 text-4xl font-semibold tracking-tight text-balance md:text-6xl">
                Identidade, gestão e servidores da prefeitura, com software livre.
              </h1>
              <p className="text-fd-muted-foreground mb-8 max-w-xl text-lg leading-8">
                O conjunto de servidor e gestão que acompanha a Estação Beta, a distro Linux da Fundação Beta para o setor público. Peças abertas, ligadas ao que o órgão já tem.
              </p>
              <div className="flex flex-col gap-3 sm:flex-row">
                <Link href="/testar" className={`${botao} bg-fd-primary text-fd-primary-foreground shadow-lg hover:opacity-90`}>
                  <FlaskConical className="mr-2 size-4" aria-hidden />
                  Testar
                </Link>
                <Link href="/docs" className={`${botao} border-fd-border hover:bg-fd-accent border`}>
                  <BookOpen className="mr-2 size-4" aria-hidden />
                  Documentação
                </Link>
              </div>
            </div>
            <Imagem nome="hero-alicerce" alt="Ilustração: camadas de identidade, gestão e servidores sustentando as estações de uma prefeitura" width={1200} height={900} prioridade className="shadow-2xl" />
          </div>
        </section>

        <section className="border-fd-border border-b" aria-label="Em números e fatos">
          <dl className="mx-auto grid max-w-6xl grid-cols-2 gap-6 px-6 py-8 md:grid-cols-4">
            {confianca.map(([rotulo, valor, nota]) => (
              <div key={rotulo}>
                <dt className="text-fd-muted-foreground text-xs font-semibold tracking-wider uppercase">{rotulo}</dt>
                <dd className="font-heading text-2xl font-semibold">{valor}</dd>
                <dd className="text-fd-muted-foreground text-sm">{nota}</dd>
              </div>
            ))}
          </dl>
        </section>

        <section className="mx-auto max-w-6xl space-y-20 px-6 py-16" aria-labelledby="h-valor">
          <div>
            <h2 id="h-valor" className="font-heading mb-3 text-3xl font-semibold tracking-tight md:text-4xl">O que ele resolve</h2>
            <p className="text-fd-muted-foreground max-w-3xl leading-7">
              Contas espalhadas, máquinas sem inventário, servidores improvisados e pouca visibilidade de segurança. O Alicerce junta peças abertas para isso.
            </p>
          </div>
          {frentes.map((f, i) => (
            <div key={f.id} id={f.id} className="grid items-center gap-10 lg:grid-cols-2">
              <div className={i % 2 === 1 ? 'lg:order-2' : ''}>
                <Imagem nome={f.imagem} alt={f.alt} width={1200} height={800} className="shadow-xl" />
              </div>
              <div>
                <h3 className="font-heading mb-3 text-2xl font-semibold tracking-tight md:text-3xl">{f.titulo}</h3>
                <p className="text-fd-muted-foreground mb-5 leading-7">{f.texto}</p>
                <ul className="mb-5 space-y-2 text-sm">
                  {f.pontos.map((p) => (
                    <li key={p} className="flex gap-2">
                      <Check className="text-fd-primary mt-0.5 size-4 shrink-0" aria-hidden />
                      <span>{p}</span>
                    </li>
                  ))}
                </ul>
                <Link href={f.href} className="text-fd-primary inline-flex items-center text-sm font-semibold underline-offset-4 hover:underline">
                  Ver como funciona
                  <ArrowRight className="ml-1.5 size-4" aria-hidden />
                </Link>
              </div>
            </div>
          ))}
        </section>

        <section className="bg-fd-card border-fd-border border-y" aria-labelledby="h-pecas">
          <div className="mx-auto max-w-6xl px-6 py-16">
            <h2 id="h-pecas" className="font-heading mb-3 text-3xl font-semibold tracking-tight md:text-4xl">As peças de servidor e defesa</h2>
            <p className="text-fd-muted-foreground mb-8 max-w-3xl leading-7">Cada peça é opcional e entra por porte: pequeno, médio ou grande.</p>
            <ul className="grid gap-6 md:grid-cols-3">
              {pecas.map((p) => (
                <li key={p.titulo} className={`${cartao} bg-fd-background overflow-hidden`}>
                  <Imagem nome={p.imagem} alt={p.alt} width={800} height={500} className="rounded-none" />
                  <div className="p-6">
                    <h3 className="font-heading mb-2 flex items-center gap-2 text-lg font-semibold">
                      <p.Icon className="text-fd-primary size-5" aria-hidden />
                      <Link className="hover:underline" href={p.href}>{p.titulo}</Link>
                    </h3>
                    <p className="text-fd-muted-foreground text-sm leading-6">{p.texto}</p>
                  </div>
                </li>
              ))}
            </ul>
          </div>
        </section>

        <section className="mx-auto max-w-6xl px-6 py-16" aria-labelledby="h-passos">
          <h2 id="h-passos" className="font-heading mb-8 text-3xl font-semibold tracking-tight md:text-4xl">Como funciona, em 3 passos</h2>
          <ol className="grid gap-6 md:grid-cols-3">
            {passos.map(({ titulo, texto, Icon }, i) => (
              <li key={titulo} className={`${cartao} p-6`}>
                <span className="bg-fd-primary/10 text-fd-primary mb-4 flex size-11 items-center justify-center rounded-xl">
                  <Icon className="size-6" aria-hidden />
                </span>
                <p className="text-fd-muted-foreground mb-1 text-xs font-semibold tracking-wider uppercase">Passo {i + 1}</p>
                <h3 className="font-heading mb-2 text-lg font-semibold">{titulo}</h3>
                <p className="text-fd-muted-foreground text-sm leading-6">{texto}</p>
              </li>
            ))}
          </ol>
        </section>

        <section className="bg-fd-card border-fd-border border-y" aria-labelledby="h-antes">
          <div className="mx-auto max-w-6xl px-6 py-16">
            <h2 id="h-antes" className="font-heading mb-8 text-3xl font-semibold tracking-tight md:text-4xl">Antes e depois</h2>
            <div className="grid gap-6 md:grid-cols-2">
              <div className="border-fd-border bg-fd-background rounded-2xl border p-6">
                <h3 className="font-heading mb-4 text-lg font-semibold">Sem o Alicerce</h3>
                <ul className="space-y-2 text-sm">
                  {antes.map((x) => (
                    <li key={x} className="text-fd-muted-foreground flex gap-2"><X className="mt-0.5 size-4 shrink-0" aria-hidden />{x}</li>
                  ))}
                </ul>
              </div>
              <div className="border-fd-primary bg-fd-background rounded-2xl border-2 p-6">
                <h3 className="font-heading mb-4 text-lg font-semibold">Com o Alicerce, pelo desenho</h3>
                <ul className="space-y-2 text-sm">
                  {depois.map((x) => (
                    <li key={x} className="flex gap-2"><Check className="text-fd-primary mt-0.5 size-4 shrink-0" aria-hidden />{x}</li>
                  ))}
                </ul>
              </div>
            </div>
          </div>
        </section>

        <section className="mx-auto max-w-6xl px-6 py-16" aria-labelledby="h-estagio">
          <h2 id="h-estagio" className="font-heading mb-3 text-3xl font-semibold tracking-tight md:text-4xl">Em que estágio está</h2>
          <p className="max-w-3xl leading-7">
            Versão {VERSAO}. Das {total} specs do Alicerce, <strong>{c.conteiner} têm protótipo provado em contêiner</strong>, <strong>{c.documento} existem só como documento</strong> e{' '}
            <strong>{c.bloqueado} estão bloqueadas</strong>. <strong>{c['maquina-real']} foram provadas em máquina real.</strong>
          </p>
          <IlustracaoEstagios />
          <p className="text-fd-muted-foreground max-w-3xl text-sm leading-6">
            Contêiner mostra que o código roda e passa nos testes do laboratório. Não mostra desempenho em hardware x86 nem uso por servidores públicos. Dado do ROADMAP
            {dados.roadmap.data ? ` de ${dados.roadmap.data}` : ''}.{' '}
            <Link className="text-fd-primary underline underline-offset-4" href="/estado">Estado e roteiro</Link>.
          </p>
        </section>

        <section className="bg-fd-card border-fd-border border-y" aria-labelledby="h-quem">
          <div className="mx-auto max-w-6xl px-6 py-16">
            <h2 id="h-quem" className="font-heading mb-8 text-3xl font-semibold tracking-tight md:text-4xl">Para quem é</h2>
            <ul className="grid gap-5 md:grid-cols-2 lg:grid-cols-3">
              {publicos.map(([t, d, h]) => (
                <li key={t} className={`${cartao} bg-fd-background p-6`}>
                  <h3 className="font-heading mb-1 text-base font-semibold">{t}</h3>
                  <p className="text-fd-muted-foreground text-sm leading-6">{d}</p>
                  <p className="mt-3 text-sm"><Link className="text-fd-primary underline underline-offset-4" href={h}>Começar por aqui</Link></p>
                </li>
              ))}
            </ul>
          </div>
        </section>

        <section className="mx-auto max-w-3xl px-6 py-16" aria-labelledby="h-faq">
          <h2 id="h-faq" className="font-heading mb-6 text-3xl font-semibold tracking-tight md:text-4xl">Perguntas rápidas</h2>
          <div className="space-y-3">
            {perguntas.map(([q, r]) => (
              <details key={q} className="border-fd-border bg-fd-card group rounded-xl border p-4">
                <summary className="flex cursor-pointer list-none items-center justify-between gap-3 font-semibold">
                  {q}
                  <ChevronDown className="size-4 shrink-0 transition-transform group-open:rotate-180" aria-hidden />
                </summary>
                <p className="text-fd-muted-foreground mt-3 text-sm leading-6">{r}</p>
              </details>
            ))}
          </div>
          <p className="mt-4 text-sm"><Link className="text-fd-primary underline underline-offset-4" href="/perguntas">Todas as perguntas</Link></p>
        </section>

        <section className="from-fd-primary/15 border-fd-border border-t bg-gradient-to-t to-transparent" aria-labelledby="h-cta">
          <div className="mx-auto flex max-w-6xl flex-col items-start gap-6 px-6 py-16 md:flex-row md:items-center md:justify-between">
            <div className="max-w-2xl">
              <h2 id="h-cta" className="font-heading mb-3 text-3xl font-semibold tracking-tight">Teste no laboratório e conte o que viu</h2>
              <p className="text-fd-muted-foreground text-sm leading-6">
                Não é um produto pronto para contratar. Não promete prazo, preço, economia nem conformidade jurídica, e não indica parceria nem apoio de órgão. Betim é o ambiente de
                homologação, não um cliente.
              </p>
            </div>
            <div className="flex flex-wrap gap-3">
              <Link href="/testar" className={`${botao} bg-fd-primary text-fd-primary-foreground hover:opacity-90`}>Testar</Link>
              <Link href="/docs" className={`${botao} border-fd-border hover:bg-fd-accent border`}>Documentação</Link>
              <Link href="/participar" className={`${botao} border-fd-border hover:bg-fd-accent border`}>
                <GitPullRequest className="mr-2 size-4" aria-hidden />
                Participar
              </Link>
            </div>
          </div>
        </section>
      </main>
    </HomeLayout>
  );
}
