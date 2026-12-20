import Link from 'next/link';
import { HomeLayout } from 'fumadocs-ui/layouts/home';
import { ArrowRight, Cpu, HardDriveDownload, Layers, MonitorCog, PackageCheck, ShieldCheck, Usb } from 'lucide-react';
import { baseOptions } from '@/lib/layout.shared';
import dados, { dataRoadmap, niveis, nenhumReal, totalSpecs } from '@/lib/dados';

const secoes = [
  { href: '/docs/edicoes', titulo: 'Edições', texto: 'Lite, Comum, Escolar e Workstation, com o piso de hardware de cada uma.', Icon: Layers },
  { href: '/docs/instalado', titulo: 'O que vem instalado', texto: 'Chromium gerenciado, escritório ArtCraft e nenhuma instalação sem a TI.', Icon: PackageCheck },
  { href: '/docs/seguranca', titulo: 'Segurança e travas', texto: 'O que o usuário comum não consegue mudar e o que cada teste provou.', Icon: ShieldCheck },
  { href: '/docs/instalador', titulo: 'Instalador por perfil', texto: 'O instalador pergunta o uso da máquina e aplica o perfil.', Icon: HardDriveDownload },
  { href: '/docs/windows', titulo: 'Convivência com Windows', texto: 'Kit de instalação e de políticas de grupo para as máquinas que continuam em Windows.', Icon: MonitorCog },
  { href: '/docs/pendrive', titulo: 'Pendrive de teste', texto: 'Guias públicos para testar em uma máquina sem alterar o disco.', Icon: Usb },
  { href: '/docs/hardware', titulo: 'Hardware e obsolescência', texto: 'Como classificar a vida útil das máquinas do parque.', Icon: Cpu }
];

const linhasNivel: [keyof typeof niveis, string][] = [
  ['conteiner', 'Protótipo provado em contêiner'],
  ['desenho', 'Desenho com teste estático'],
  ['documento', 'Só documento'],
  ['bloqueado', 'Bloqueado'],
  ['real', 'Provado em máquina real']
];

export default function Home() {
  const propostas = dados.adrs.filter((a) => a.classe === 'proposto').length;
  return (
    <HomeLayout {...baseOptions()}>
      <main id="conteudo" tabIndex={-1} className="bg-fd-background text-fd-foreground outline-none">
        <section className="mx-auto max-w-5xl px-6 py-12 md:py-16">
          <p className="text-fd-primary text-sm font-semibold tracking-wider uppercase">Fundação Beta</p>
          <h1 className="font-heading mt-2 text-4xl font-semibold tracking-tight md:text-5xl">Estação Beta</h1>
          <p className="text-fd-muted-foreground mt-4 max-w-3xl text-lg leading-8">
            Distribuição Linux aberta para os computadores do setor público. Custo zero de licença, navegador e escritório definidos pela TI, e nenhuma instalação feita pelo usuário por conta própria.
          </p>
          <p className="mt-3 max-w-3xl text-sm leading-6">
            Para gestor municipal, TI de prefeitura, escola e comunidade. A Prefeitura de Betim é o ambiente de homologação.
          </p>
          <div className="mt-6 flex flex-wrap gap-3">
            <Link href="/docs" className="bg-fd-primary text-fd-primary-foreground inline-flex items-center gap-2 rounded-lg px-4 py-2 text-sm font-semibold">
              O que é a Estação <ArrowRight className="size-4" aria-hidden />
            </Link>
            <Link href="/docs/estado-do-projeto" className="border-fd-border inline-flex items-center gap-2 rounded-lg border px-4 py-2 text-sm font-semibold">
              Estado do projeto
            </Link>
          </div>
        </section>

        <section className="mx-auto max-w-5xl px-6 pb-8" aria-labelledby="prova">
          <div className="border-fd-border bg-fd-card rounded-xl border p-5">
            <h2 id="prova" className="font-heading text-lg font-semibold">Quanto já foi provado</h2>
            <p className="text-fd-muted-foreground mt-1 text-sm leading-6">
              {totalSpecs} especificações no ROADMAP{dataRoadmap ? ` de ${dataRoadmap}` : ''}.{' '}
              {nenhumReal ? 'Nenhum resultado do repositório vem de máquina real.' : ''}
            </p>
            <ul className="mt-3 grid gap-2 text-sm sm:grid-cols-2">
              {linhasNivel.map(([k, rotulo]) => (
                <li key={k} className="flex justify-between gap-4 border-b border-dashed border-fd-border py-1">
                  <span>{rotulo}</span>
                  <strong>{niveis[k]}</strong>
                </li>
              ))}
            </ul>
            <p className="text-fd-muted-foreground mt-3 text-sm leading-6">
              {propostas} das {dados.adrs.length} decisões estão como proposta, que depende de confirmação ou de medição. A página <Link className="underline underline-offset-4" href="/docs/baixar">Baixar</Link> explica por que ainda não há imagem publicada.
            </p>
          </div>
        </section>

        <section className="mx-auto max-w-5xl px-6 pb-16" aria-labelledby="secoes">
          <h2 id="secoes" className="font-heading text-xl font-semibold">Explore</h2>
          <ul className="mt-4 grid gap-3 sm:grid-cols-2 lg:grid-cols-3">
            {secoes.map(({ href, titulo, texto, Icon }) => (
              <li key={href}>
                <Link href={href} className="border-fd-border bg-fd-card hover:border-estacao/50 block h-full rounded-xl border p-5">
                  <span className="bg-estacao/10 text-fd-primary mb-3 flex size-9 items-center justify-center rounded-lg">
                    <Icon className="size-5" aria-hidden />
                  </span>
                  <span className="text-sm font-semibold">{titulo}</span>
                  <span className="text-fd-muted-foreground mt-1 block text-sm leading-6">{texto}</span>
                </Link>
              </li>
            ))}
          </ul>
        </section>
      </main>
    </HomeLayout>
  );
}
