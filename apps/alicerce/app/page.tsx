import Link from 'next/link';
import { HomeLayout } from 'fumadocs-ui/layouts/home';
import { ArrowRight, ClipboardList, Gauge, KeyRound, Server, ShieldCheck, type LucideIcon } from 'lucide-react';
import { baseOptions } from '@/lib/layout.shared';
import { dados } from '@/lib/dados';

const pecas: { id: string; titulo: string; texto: string; Icon: LucideIcon; href: string }[] = [
  { id: 'identidade', titulo: 'Identidade', Icon: KeyRound, href: '/docs/identidade', texto: 'Um cadastro único de servidores e contas, com login único (SSO) nos sistemas. Samba AD e Keycloak.' },
  { id: 'gestao', titulo: 'Gestão', Icon: ClipboardList, href: '/docs/gestao', texto: 'BETA Agente, painel Fleet Free, telemetria sem dado pessoal e configuração como código por prefeitura.' },
  { id: 'servidores', titulo: 'Servidores', Icon: Server, href: '/docs/servidores', texto: 'Dokploy, e-mail e arquivos (Workspace), cofre de senhas (Vaultwarden) e DNS com filtro (Blocky), em portes P, M e G.' },
  { id: 'seguranca', titulo: 'Segurança', Icon: ShieldCheck, href: '/docs/seguranca', texto: 'Detecção com Wazuh 5, antivírus nos pontos de passagem, cadeia de software assinada e modelo de ameaças.' }
];

const botao = 'inline-flex items-center justify-center rounded-full px-7 py-3 text-sm font-semibold transition-colors';

export default function HomePage() {
  const c = dados.roadmap.contagem;
  const total = dados.roadmap.specs.length;
  return (
    <HomeLayout {...baseOptions()}>
      <main id="conteudo" tabIndex={-1} className="bg-fd-background text-fd-foreground outline-none">
        <section className="border-fd-border border-b">
          <div className="mx-auto max-w-6xl px-6 py-14 md:py-20">
            <p className="text-fd-primary mb-4 text-sm font-semibold">Projeto da Fundação Beta · código aberto · custo zero de licença</p>
            <h1 className="font-heading mb-5 max-w-3xl text-4xl font-semibold tracking-tight text-balance md:text-5xl">
              O servidor e a gestão que ficam ao redor da Estação Beta.
            </h1>
            <p className="text-fd-muted-foreground mb-8 max-w-2xl text-lg leading-8">
              O BETA Alicerce reúne identidade, gestão, servidores e segurança para a TI de uma prefeitura. Cada peça é opcional e se liga ao que o órgão já tem.
              Este site mostra o que está escrito, o que foi testado e o que ainda falta provar.
            </p>
            <div className="flex flex-col gap-3 sm:flex-row">
              <Link href="/docs/inicio" className={`${botao} bg-fd-primary text-fd-primary-foreground hover:opacity-90`}>
                Entender o Alicerce
                <ArrowRight className="ml-2 size-4" aria-hidden />
              </Link>
              <Link href="/docs/estado" className={`${botao} border-fd-border hover:bg-fd-accent border`}>
                <Gauge className="mr-2 size-4" aria-hidden />
                Ver o estado do projeto
              </Link>
            </div>
          </div>
        </section>

        <section className="mx-auto max-w-6xl px-6 py-14" aria-labelledby="h-pecas">
          <h2 id="h-pecas" className="font-heading mb-3 text-2xl font-semibold tracking-tight md:text-3xl">As quatro frentes</h2>
          <p className="text-fd-muted-foreground mb-6 max-w-3xl leading-7">
            Cada frente tem specs (o que e por quê), planos, tarefas e decisões registradas no repositório. O site copia esses textos sem reescrevê-los.
          </p>
          <ul className="grid gap-4 sm:grid-cols-2 lg:grid-cols-4">
            {pecas.map(({ id, titulo, texto, Icon, href }) => {
              const n = dados.dominios.find((d) => d.id === id)?.specs ?? 0;
              return (
                <li key={id} className="border-fd-border bg-fd-card rounded-xl border p-5">
                  <span className="bg-fd-primary/10 text-fd-primary mb-3 flex size-10 items-center justify-center rounded-lg">
                    <Icon className="size-5" aria-hidden />
                  </span>
                  <h3 className="font-heading mb-1 text-lg font-semibold">
                    <Link className="hover:underline" href={href}>{titulo}</Link>
                  </h3>
                  <p className="text-sm leading-6">{texto}</p>
                  <p className="text-fd-muted-foreground mt-2 text-xs">{n} specs</p>
                </li>
              );
            })}
          </ul>
        </section>

        <section className="bg-fd-card border-fd-border border-y" aria-labelledby="h-estado">
          <div className="mx-auto max-w-6xl px-6 py-14">
            <h2 id="h-estado" className="font-heading mb-3 text-2xl font-semibold tracking-tight md:text-3xl">Estado, sem enfeite</h2>
            <p className="max-w-3xl leading-7">
              Das {total} specs do Alicerce, <strong>{c.conteiner} estão provadas em contêiner</strong> (Docker Desktop em Mac, arm64), <strong>{c.documento} só em documento</strong> e{' '}
              <strong>{c.bloqueado} bloqueadas</strong>. <strong>{c['maquina-real']} foram provadas em máquina real.</strong> Nenhum resultado do repositório vem de máquina física.
            </p>
            <p className="text-fd-muted-foreground mt-3 max-w-3xl text-sm leading-6">
              Fonte: ROADMAP do repositório{dados.roadmap.data ? `, de ${dados.roadmap.data}` : ''}. Contêiner mostra que o código roda e passa nos testes; não mostra desempenho em
              hardware x86 nem comportamento em Windows.{' '}
              <Link className="text-fd-primary underline underline-offset-4" href="/docs/estado">Ver spec por spec</Link>.
            </p>
          </div>
        </section>

        <section className="mx-auto max-w-6xl px-6 py-14" aria-labelledby="h-quem">
          <h2 id="h-quem" className="font-heading mb-6 text-2xl font-semibold tracking-tight md:text-3xl">Para quem é</h2>
          <ul className="grid gap-4 md:grid-cols-3">
            {[
              ['Gestor de TI e secretário de administração', 'Entender o que o Alicerce entrega, o que já foi testado e o que falta antes de qualquer piloto.', '/docs/inicio'],
              ['Integrador', 'Ver contratos, módulos e decisões: esquema do tenant, telemetria, módulos OpenTofu, imagem do servidor.', '/docs/gestao'],
              ['Comunidade', 'Ler as specs e as decisões, rodar os laboratórios e abrir issue ou pull request.', '/docs/contribuir']
            ].map(([t, d, h]) => (
              <li key={t} className="border-fd-border bg-fd-card rounded-xl border p-5">
                <h3 className="font-heading mb-1 text-base font-semibold">{t}</h3>
                <p className="text-fd-muted-foreground text-sm leading-6">{d}</p>
                <p className="mt-3 text-sm"><Link className="text-fd-primary underline underline-offset-4" href={h}>Começar por aqui</Link></p>
              </li>
            ))}
          </ul>
          <p className="mt-8 max-w-3xl text-sm leading-6">
            <strong>O que este site não é.</strong> Não é um produto pronto para contratar, não promete prazo, preço, economia nem conformidade jurídica, e não indica parceria nem apoio de órgão.
            Betim é o ambiente de homologação do projeto, não um cliente.
          </p>
        </section>
      </main>
    </HomeLayout>
  );
}
