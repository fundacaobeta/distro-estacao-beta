import Link from 'next/link';
import { HomeLayout } from 'fumadocs-ui/layouts/home';
import { ArrowRight, FlaskConical, GitPullRequest, KeyRound, MonitorCheck, Server, ShieldCheck, FileCode2, type LucideIcon } from 'lucide-react';
import { baseOptions } from '@/lib/layout.shared';
import { dados } from '@/lib/dados';
import { VERSAO } from '@/lib/versao';
import { FaixaEstagio } from '@/components/FaixaEstagio';
import { IlustracaoEstagios, IlustracaoInicio } from '@/components/Ilustracoes';

const valores: { titulo: string; texto: string; Icon: LucideIcon; href: string }[] = [
  {
    titulo: 'Um cadastro, um login',
    texto: 'O desenho prevê uma identidade única por prefeitura, com Samba AD e Keycloak, para entrar no computador e nos sistemas com a mesma conta.',
    Icon: KeyRound,
    href: '/como-funciona#entrar-no-computador-e-nos-sistemas'
  },
  {
    titulo: 'Máquinas à vista, sem vigiar pessoas',
    texto: 'O BETA Agente e o painel Fleet Free mostram inventário e saúde das máquinas. O contrato de telemetria recusa URL, título, e-mail e usuário.',
    Icon: MonitorCheck,
    href: '/como-funciona#acompanhar-as-máquinas'
  },
  {
    titulo: 'Configuração que se audita',
    texto: 'Cada prefeitura descreve tudo em um repositório Git. A estação só aplica pacote assinado e volta atrás se algo falhar.',
    Icon: FileCode2,
    href: '/como-funciona#configuração-como-código'
  },
  {
    titulo: 'Servidores e defesa sob medida',
    texto: 'Dokploy, e-mail e arquivos, cofre de senhas, DNS com filtro, detecção e antivírus, em portes P, M e G. Cada peça é opcional.',
    Icon: Server,
    href: '/pecas'
  }
];

const publicos = [
  ['Gestor e secretário de administração', 'Entender o que o produto é, em que estágio está e o que ele não promete.', '/produto'],
  ['TI de prefeitura', 'Ver as peças, os portes e o que dá para testar hoje no laboratório.', '/pecas'],
  ['Escola e setores', 'O filtro de DNS tem um perfil mais restrito para a edição Escolar da Estação.', '/pecas'],
  ['Integrador', 'Achar os contratos (tenant, telemetria) e os módulos OpenTofu na documentação técnica.', '/tecnico'],
  ['Comunidade', 'Rodar os laboratórios, ler as decisões e abrir issue ou pull request.', '/participar']
];

const botao = 'inline-flex items-center justify-center rounded-full px-7 py-3 text-sm font-semibold transition-colors';

export default function HomePage() {
  const c = dados.roadmap.contagem;
  const total = dados.roadmap.specs.length;
  return (
    <HomeLayout {...baseOptions()}>
      <FaixaEstagio />
      <main id="conteudo" tabIndex={-1} className="bg-fd-background text-fd-foreground outline-none">
        <section className="border-fd-border from-fd-primary/10 border-b bg-gradient-to-b to-transparent">
          <div className="mx-auto grid max-w-6xl items-center gap-10 px-6 py-14 md:py-20 lg:grid-cols-[1.1fr_0.9fr]">
            <div>
              <p className="text-fd-primary mb-4 text-sm font-semibold">Projeto da Fundação Beta · código aberto · custo zero de licença</p>
              <h1 className="font-heading mb-5 text-4xl font-semibold tracking-tight text-balance md:text-5xl">
                Identidade, gestão e servidores da prefeitura, com software livre.
              </h1>
              <p className="text-fd-muted-foreground mb-8 max-w-xl text-lg leading-8">
                O BETA Alicerce é o conjunto de servidor e gestão que acompanha a Estação Beta, a distro Linux da Fundação Beta para o setor público.
              </p>
              <div className="flex flex-col gap-3 sm:flex-row">
                <Link href="/testar" className={`${botao} bg-fd-primary text-fd-primary-foreground hover:opacity-90`}>
                  <FlaskConical className="mr-2 size-4" aria-hidden />
                  Testar
                </Link>
                <Link href="/participar" className={`${botao} border-fd-border hover:bg-fd-accent border`}>
                  <GitPullRequest className="mr-2 size-4" aria-hidden />
                  Participar
                </Link>
                <Link href="/produto" className={`${botao} text-fd-primary hover:bg-fd-accent`}>
                  Entender o produto
                  <ArrowRight className="ml-2 size-4" aria-hidden />
                </Link>
              </div>
            </div>
            <IlustracaoInicio />
          </div>
        </section>

        <section className="mx-auto max-w-6xl px-6 py-16" aria-labelledby="h-valor">
          <h2 id="h-valor" className="font-heading mb-3 text-2xl font-semibold tracking-tight md:text-3xl">O que ele resolve</h2>
          <p className="text-fd-muted-foreground mb-8 max-w-3xl leading-7">
            Contas espalhadas, máquinas sem inventário, servidores improvisados e pouca visibilidade de segurança. O Alicerce junta peças abertas para isso e se liga ao que o órgão já tem.
          </p>
          <ul className="grid gap-5 sm:grid-cols-2 lg:grid-cols-4">
            {valores.map(({ titulo, texto, Icon, href }) => (
              <li key={titulo} className="border-fd-border bg-fd-card hover:border-fd-primary rounded-2xl border p-6 transition-colors">
                <span className="bg-fd-primary/10 text-fd-primary mb-4 flex size-11 items-center justify-center rounded-xl">
                  <Icon className="size-6" aria-hidden />
                </span>
                <h3 className="font-heading mb-2 text-lg leading-snug font-semibold">
                  <Link className="hover:underline" href={href}>{titulo}</Link>
                </h3>
                <p className="text-fd-muted-foreground text-sm leading-6">{texto}</p>
              </li>
            ))}
          </ul>
        </section>

        <section className="bg-fd-card border-fd-border border-y" aria-labelledby="h-estagio">
          <div className="mx-auto max-w-6xl px-6 py-16">
            <h2 id="h-estagio" className="font-heading mb-3 text-2xl font-semibold tracking-tight md:text-3xl">Em que estágio está</h2>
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
          </div>
        </section>

        <section className="mx-auto max-w-6xl px-6 py-16" aria-labelledby="h-quem">
          <h2 id="h-quem" className="font-heading mb-8 text-2xl font-semibold tracking-tight md:text-3xl">Para quem é</h2>
          <ul className="grid gap-5 md:grid-cols-2 lg:grid-cols-3">
            {publicos.map(([t, d, h]) => (
              <li key={t} className="border-fd-border bg-fd-card rounded-2xl border p-6">
                <h3 className="font-heading mb-1 text-base font-semibold">{t}</h3>
                <p className="text-fd-muted-foreground text-sm leading-6">{d}</p>
                <p className="mt-3 text-sm"><Link className="text-fd-primary underline underline-offset-4" href={h}>Começar por aqui</Link></p>
              </li>
            ))}
          </ul>
        </section>

        <section className="border-fd-border border-t" aria-labelledby="h-cta">
          <div className="mx-auto flex max-w-6xl flex-col items-start gap-6 px-6 py-14 md:flex-row md:items-center md:justify-between">
            <div className="max-w-2xl">
              <h2 id="h-cta" className="font-heading mb-2 flex items-center gap-2 text-2xl font-semibold tracking-tight">
                <ShieldCheck className="text-fd-primary size-6" aria-hidden />
                O que este projeto não é
              </h2>
              <p className="text-fd-muted-foreground text-sm leading-6">
                Não é um produto pronto para contratar. Não promete prazo, preço, economia nem conformidade jurídica, e não indica parceria nem apoio de órgão. Betim é o ambiente de
                homologação, não um cliente.
              </p>
            </div>
            <div className="flex gap-3">
              <Link href="/testar" className={`${botao} bg-fd-primary text-fd-primary-foreground hover:opacity-90`}>Testar</Link>
              <Link href="/participar" className={`${botao} border-fd-border hover:bg-fd-accent border`}>Participar</Link>
            </div>
          </div>
        </section>
      </main>
    </HomeLayout>
  );
}
