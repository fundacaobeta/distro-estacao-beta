import Link from 'next/link';
import { ArrowRight, FlaskConical, HardDriveDownload, Info, Lock, MonitorCog, Users, Wallet } from 'lucide-react';
import { DiagramaVisaoGeral } from '@/components/Ilustracoes';
import { dataRoadmap, nenhumReal } from '@/lib/dados';
import { VERSAO } from '@/lib/versao';

const valores = [
  {
    Icon: Wallet,
    titulo: 'Sem licença para pagar',
    texto: 'Só entram componentes livres. Nenhuma função depende de edição paga de terceiros.',
    href: '/produto'
  },
  {
    Icon: Lock,
    titulo: 'A TI no controle',
    texto: 'O usuário comum não instala programas por conta própria. Navegador e escritório vêm definidos pela TI.',
    href: '/seguranca'
  },
  {
    Icon: HardDriveDownload,
    titulo: 'Instalação pelo uso da máquina',
    texto: 'O instalador pergunta para que a máquina serve e aplica o perfil: atendimento, escola, engenharia e outros.',
    href: '/como-funciona'
  },
  {
    Icon: MonitorCog,
    titulo: 'Máquinas antigas e Windows',
    texto: 'A edição Lite mira máquinas de 2 GB. Quem continua em Windows recebe um kit de instalação e de políticas.',
    href: '/edicoes'
  }
];

const botao = 'inline-flex items-center gap-2 rounded-lg px-5 py-2.5 text-sm font-semibold';

export default function Home() {
  return (
    <main id="conteudo" tabIndex={-1} className="bg-fd-background text-fd-foreground outline-none">
      <section className="from-estacao/10 relative overflow-hidden bg-gradient-to-b to-transparent">
        <div className="mx-auto max-w-5xl px-6 pb-14 pt-14 md:pb-20 md:pt-24">
          <p className="text-fd-primary text-sm font-semibold uppercase tracking-wider">Fundação Beta · distro Linux para o setor público</p>
          <h1 className="font-heading mt-3 max-w-3xl text-4xl font-semibold leading-[1.1] tracking-tight md:text-6xl">
            O computador da repartição, definido pela TI.
          </h1>
          <p className="text-fd-muted-foreground mt-5 max-w-2xl text-lg leading-8 md:text-xl md:leading-9">
            A Estação Beta é uma distribuição Linux aberta para prefeituras, escolas e órgãos públicos, com navegador e escritório gerenciados e instalação por perfil de uso.
          </p>
          <div className="mt-8 flex flex-wrap gap-3">
            <Link href="/testar" className={`${botao} bg-fd-primary text-fd-primary-foreground`}>
              Testar <ArrowRight className="size-4" aria-hidden />
            </Link>
            <Link href="/participar" className={`${botao} border-fd-border hover:bg-fd-accent border`}>
              Participar <Users className="size-4" aria-hidden />
            </Link>
            <Link href="/produto" className={`${botao} text-fd-primary underline underline-offset-4`}>
              Entender o produto
            </Link>
          </div>
        </div>
      </section>

      <section className="mx-auto max-w-5xl px-6" aria-label="Estágio do projeto">
        <div className="border-estacao/40 bg-estacao/5 flex flex-wrap items-start gap-3 rounded-2xl border p-4 md:items-center">
          <Info className="text-fd-primary mt-0.5 size-5 shrink-0 md:mt-0" aria-hidden />
          <p className="text-sm leading-6">
            <strong>Versão {VERSAO}: protótipo testado em contêiner, ainda sem máquina real.</strong>{' '}
            {nenhumReal ? 'Nenhum resultado do repositório vem de máquina real. ' : ''}
            {dataRoadmap ? `Estado conforme o ROADMAP de ${dataRoadmap}. ` : ''}
            <Link href="/estado" className="text-fd-primary font-semibold underline underline-offset-4">Ver o que funciona e o que falta</Link>
          </p>
        </div>
      </section>

      <section className="mx-auto max-w-5xl px-6 py-16" aria-labelledby="valor">
        <h2 id="valor" className="font-heading text-3xl font-semibold tracking-tight">O que a Estação propõe</h2>
        <ul className="mt-8 grid gap-4 sm:grid-cols-2">
          {valores.map(({ Icon, titulo, texto, href }) => (
            <li key={titulo}>
              <Link href={href} className="border-fd-border bg-fd-card hover:border-estacao/60 group block h-full rounded-2xl border p-6 transition-colors">
                <span className="bg-estacao/10 text-fd-primary mb-4 flex size-11 items-center justify-center rounded-xl">
                  <Icon className="size-5" aria-hidden />
                </span>
                <span className="font-heading block text-lg font-semibold">{titulo}</span>
                <span className="text-fd-muted-foreground mt-2 block text-sm leading-7">{texto}</span>
              </Link>
            </li>
          ))}
        </ul>
      </section>

      <section className="mx-auto max-w-5xl px-6 pb-8" aria-labelledby="como">
        <h2 id="como" className="font-heading text-3xl font-semibold tracking-tight">Como chega às máquinas</h2>
        <p className="text-fd-muted-foreground mt-3 max-w-2xl leading-7">
          A TI escreve a configuração como código. A estação aplica o que a TI aprovou, e o usuário trabalha dentro do catálogo.
        </p>
        <DiagramaVisaoGeral />
        <p>
          <Link href="/como-funciona" className="text-fd-primary inline-flex items-center gap-1 text-sm font-semibold underline underline-offset-4">
            Ver como funciona, passo a passo <ArrowRight className="size-4" aria-hidden />
          </Link>
        </p>
      </section>

      <section className="mx-auto max-w-5xl px-6 py-14" aria-labelledby="chamada">
        <div className="border-fd-border bg-fd-card grid gap-6 rounded-3xl border p-8 md:grid-cols-2 md:p-10">
          <div>
            <FlaskConical className="text-fd-primary size-8" aria-hidden />
            <h2 id="chamada" className="font-heading mt-3 text-2xl font-semibold">Quer experimentar?</h2>
            <p className="text-fd-muted-foreground mt-2 text-sm leading-7">
              Ainda não há imagem para baixar. A página Testar diz o que dá para fazer hoje e o que ainda não existe.
            </p>
            <Link href="/testar" className={`${botao} bg-fd-primary text-fd-primary-foreground mt-4`}>Como testar hoje</Link>
          </div>
          <div>
            <Users className="text-fd-primary size-8" aria-hidden />
            <h2 className="font-heading mt-3 text-2xl font-semibold">Quer ajudar?</h2>
            <p className="text-fd-muted-foreground mt-2 text-sm leading-7">
              O projeto é aberto. TI de prefeitura, escolas, quem programa e quem escreve podem contribuir.
            </p>
            <Link href="/participar" className={`${botao} border-fd-border hover:bg-fd-accent mt-4 border`}>Como participar</Link>
          </div>
        </div>
        <p className="text-fd-muted-foreground mt-6 text-sm">
          A Prefeitura de Betim é o ambiente de homologação do produto, e não um cliente.
        </p>
      </section>
    </main>
  );
}
