import Link from 'next/link';
import { ArrowRight, BookOpen, Check, ChevronDown, FlaskConical, GitPullRequest, HardDriveDownload, Lock, MonitorCog, X, Wallet, type LucideIcon } from 'lucide-react';
import { Imagem } from '@/components/Imagem';
import { DiagramaVisaoGeral } from '@/components/Ilustracoes';
import { dataRoadmap, edicoes, niveis, nenhumReal } from '@/lib/dados';
import { VERSAO } from '@/lib/versao';

const confianca = [
  ['Versão', VERSAO, 'protótipo'],
  ['Nível de prova', 'Contêiner', nenhumReal ? 'nada em máquina real' : 'veja o estado'],
  ['Código', 'Aberto', 'no GitHub'],
  ['Licença', 'Custo zero', 'só software livre']
];

const frentes: { id: string; titulo: string; texto: string; pontos: string[]; imagem: string; alt: string; href: string; link: string }[] = [
  {
    id: 'ti',
    titulo: 'A TI define, o usuário trabalha',
    texto: 'Navegador e escritório vêm definidos pela TI, e o usuário comum não instala programas por conta própria. As travas ficam na imagem, não em lembretes.',
    pontos: ['Chromium gerenciado como navegador único', 'Escritório ArtCraft, sem licença por máquina', 'Travas e telemetria sem dado de pessoa'],
    imagem: 'seguranca',
    alt: 'Ilustração: a chave da equipe de TI pousada sobre três camadas translúcidas, acima de uma placa de circuitos',
    href: '/seguranca',
    link: 'Ver segurança e privacidade'
  },
  {
    id: 'instalador',
    titulo: 'A máquina é instalada pelo uso',
    texto: 'O instalador pergunta para que a máquina serve e aplica o perfil: atendimento, escola, engenharia e outros. Usos não são edições, são perfis.',
    pontos: ['Perfil escolhido na instalação', 'Configuração da prefeitura em repositório Git', 'Atualização por imagem, com volta ao estado anterior'],
    imagem: 'instalador',
    alt: 'Ilustração: cartões de perfil de uso encaixados numa base diante do monitor, com livro, maleta e engrenagem como pictogramas',
    href: '/como-funciona',
    link: 'Ver como funciona'
  },
  {
    id: 'windows',
    titulo: 'Quem continua em Windows não fica de fora',
    texto: 'Um kit de instalação e de políticas de grupo leva o agente e as regras da TI às máquinas Windows em convivência, enquanto a migração acontece no ritmo do órgão.',
    pontos: ['Kit por versão do Windows', 'Windows 7 e XP ficam sem agente', 'A migração não tem prazo imposto pelo produto'],
    imagem: 'windows-convivencia',
    alt: 'Ilustração: um computador antigo e um notebook ligados por uma ponte em arco',
    href: '/docs/conceitos/windows',
    link: 'Ver o kit Windows'
  }
];

const legendaEdicao: Record<string, string> = {
  Lite: 'Máquinas antigas, a partir de 2 GB de RAM.',
  Comum: 'Uso diário na repartição, a partir de 4 GB.',
  Escolar: 'Escolas e laboratórios, com filtro mais restrito para alunos.',
  Workstation: 'CAD, geoprocessamento e audiovisual. Desenho ainda proposto.'
};
const altEdicao: Record<string, string> = {
  Lite: 'Ilustração: notebook antigo aberto, com colinas na tela e uma brisa leve ao redor',
  Comum: 'Ilustração: balcão de atendimento com computador, cadeira, bandeja de documentos e uma planta',
  Escolar: 'Ilustração: três mesas com computadores diante de um quadro vazio, com livros ao lado',
  Workstation: 'Ilustração: gabinete potente, monitor com um modelo tridimensional e duas engrenagens'
};

const valores: { titulo: string; texto: string; Icon: LucideIcon; href: string }[] = [
  { titulo: 'Sem licença para pagar', texto: 'Só entram componentes livres.', Icon: Wallet, href: '/produto' },
  { titulo: 'A TI no controle', texto: 'Instalação de programas só pela TI.', Icon: Lock, href: '/seguranca' },
  { titulo: 'Instalação por perfil', texto: 'O instalador pergunta o uso da máquina.', Icon: HardDriveDownload, href: '/como-funciona' },
  { titulo: 'Máquinas antigas', texto: 'A Lite mira máquinas de 2 GB.', Icon: MonitorCog, href: '/edicoes' }
];

const passos: { titulo: string; texto: string; Icon: LucideIcon }[] = [
  { titulo: 'Escolha o perfil', texto: 'A TI define edição e perfil de uso e guarda a configuração do órgão em um repositório Git.', Icon: MonitorCog },
  { titulo: 'Instale a imagem', texto: 'O instalador aplica o perfil. O sistema é uma imagem e as atualizações voltam atrás se algo falhar.', Icon: HardDriveDownload },
  { titulo: 'Trabalhe no catálogo', texto: 'O usuário usa o que a TI aprovou. Navegador e escritório já vêm definidos.', Icon: Lock }
];

const antes = ['Licença paga por máquina', 'Cada máquina configurada à mão', 'Usuário instala o que quiser', 'Máquinas antigas descartadas'];
const depois = ['Software livre, sem licença por máquina', 'Perfil aplicado na instalação', 'Só a TI instala programas', 'A edição Lite mira máquinas de 2 GB'];

const perguntas: [string, string][] = [
  ['Posso instalar na minha prefeitura?', 'Ainda não. Não há imagem nem pendrive para baixar. É um protótipo testado em contêiner, sem nenhuma peça provada em máquina real. A página Testar diz o que dá para fazer hoje.'],
  ['Preciso trocar todas as máquinas de uma vez?', 'Não. A Estação convive com Windows por meio de um kit de instalação e de políticas, no ritmo que o órgão definir.'],
  ['Quanto custa?', 'O projeto segue a regra de custo zero de licença. Este site não traz valores nem estimativa de ganho financeiro, porque nada disso foi medido.']
];

const botao = 'inline-flex items-center justify-center rounded-full px-7 py-3 text-sm font-semibold transition-all motion-safe:hover:-translate-y-0.5';
const cartao = 'border-fd-border bg-fd-card hover:border-fd-primary rounded-2xl border transition-all motion-safe:hover:-translate-y-0.5';

export default function Home() {
  const total = Object.values(niveis).reduce((a, b) => a + b, 0);
  return (
    <main id="conteudo" tabIndex={-1} className="bg-fd-background text-fd-foreground outline-none">
      <section className="border-fd-border from-estacao/15 border-b bg-gradient-to-b to-transparent">
        <div className="mx-auto grid max-w-6xl items-center gap-10 px-6 py-14 md:py-20 lg:grid-cols-2">
          <div>
            <p className="text-fd-primary mb-4 text-sm font-semibold tracking-wide uppercase">Fundação Beta · distro Linux para o setor público</p>
            <h1 className="font-heading mb-5 text-4xl font-semibold tracking-tight text-balance md:text-6xl">O computador da repartição, definido pela TI.</h1>
            <p className="text-fd-muted-foreground mb-8 max-w-xl text-lg leading-8">
              A Estação Beta é uma distribuição Linux aberta para prefeituras, escolas e órgãos públicos, com navegador e escritório gerenciados e instalação por perfil de uso.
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
          <Imagem nome="hero-estacao" alt="Ilustração: uma repartição e uma sala de aula lado a lado, com janelas amplas e computadores antigos renovados" width={1600} height={900} prioridade className="shadow-2xl" />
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
          <h2 id="h-valor" className="font-heading mb-3 text-3xl font-semibold tracking-tight md:text-4xl">O que a Estação propõe</h2>
          <p className="text-fd-muted-foreground max-w-3xl leading-7">
            Máquinas de órgão público costumam ter licença paga, configuração à mão e programas instalados sem controle. A Estação propõe o contrário, com software livre.
          </p>
        </div>
        {frentes.map((f, i) => (
          <div key={f.id} id={f.id} className="grid items-center gap-10 lg:grid-cols-2">
            <div className={i % 2 === 1 ? 'lg:order-2' : ''}>
              <Imagem nome={f.imagem} alt={f.alt} width={1200} height={900} className="shadow-xl" />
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
                {f.link}
                <ArrowRight className="ml-1.5 size-4" aria-hidden />
              </Link>
            </div>
          </div>
        ))}
        <ul className="grid gap-4 sm:grid-cols-2 lg:grid-cols-4" aria-label="Resumo">
          {valores.map(({ titulo, texto, Icon, href }) => (
            <li key={titulo}>
              <Link href={href} className={`${cartao} block h-full p-5`}>
                <span className="bg-estacao/10 text-fd-primary mb-3 flex size-10 items-center justify-center rounded-xl">
                  <Icon className="size-5" aria-hidden />
                </span>
                <span className="font-heading block font-semibold">{titulo}</span>
                <span className="text-fd-muted-foreground mt-1 block text-sm leading-6">{texto}</span>
              </Link>
            </li>
          ))}
        </ul>
      </section>

      <section className="bg-fd-card border-fd-border border-y" aria-labelledby="h-edicoes">
        <div className="mx-auto max-w-6xl px-6 py-16">
          <h2 id="h-edicoes" className="font-heading mb-3 text-3xl font-semibold tracking-tight md:text-4xl">Quatro edições</h2>
          <p className="text-fd-muted-foreground mb-8 max-w-3xl leading-7">Todas de 64 bits. A edição depende da máquina, e o uso (portaria, saúde, escola) é um perfil escolhido na instalação.</p>
          <ul className="grid gap-6 sm:grid-cols-2 lg:grid-cols-4">
            {edicoes.map((e) => (
              <li key={e.nome} className={`${cartao} bg-fd-background overflow-hidden`}>
                <Imagem nome={`edicao-${e.nome.toLowerCase()}`} alt={altEdicao[e.nome] ?? `Ilustração da edição ${e.nome}`} width={1200} height={900} className="rounded-none" />
                <div className="p-5">
                  <h3 className="font-heading mb-1 text-lg font-semibold"><Link className="hover:underline" href="/edicoes">{e.nome}</Link></h3>
                  <p className="text-fd-muted-foreground text-sm leading-6">{legendaEdicao[e.nome] ?? e.publico}</p>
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
              <span className="bg-estacao/10 text-fd-primary mb-4 flex size-11 items-center justify-center rounded-xl">
                <Icon className="size-6" aria-hidden />
              </span>
              <p className="text-fd-muted-foreground mb-1 text-xs font-semibold tracking-wider uppercase">Passo {i + 1}</p>
              <h3 className="font-heading mb-2 text-lg font-semibold">{titulo}</h3>
              <p className="text-fd-muted-foreground text-sm leading-6">{texto}</p>
            </li>
          ))}
        </ol>
        <DiagramaVisaoGeral />
        <p>
          <Link href="/como-funciona" className="text-fd-primary inline-flex items-center gap-1 text-sm font-semibold underline underline-offset-4">
            Ver como funciona, passo a passo <ArrowRight className="size-4" aria-hidden />
          </Link>
        </p>
      </section>

      <section className="bg-fd-card border-fd-border border-y" aria-labelledby="h-antes">
        <div className="mx-auto max-w-6xl px-6 py-16">
          <h2 id="h-antes" className="font-heading mb-8 text-3xl font-semibold tracking-tight md:text-4xl">Antes e depois</h2>
          <div className="grid gap-6 md:grid-cols-2">
            <div className="border-fd-border bg-fd-background rounded-2xl border p-6">
              <h3 className="font-heading mb-4 text-lg font-semibold">Hoje, em muitos órgãos</h3>
              <ul className="space-y-2 text-sm">
                {antes.map((x) => (
                  <li key={x} className="text-fd-muted-foreground flex gap-2"><X className="mt-0.5 size-4 shrink-0" aria-hidden />{x}</li>
                ))}
              </ul>
            </div>
            <div className="border-fd-primary bg-fd-background rounded-2xl border-2 p-6">
              <h3 className="font-heading mb-4 text-lg font-semibold">Com a Estação, pelo desenho</h3>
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
          Versão {VERSAO}. Das {total} especificações do ROADMAP, <strong>{niveis.conteiner} têm protótipo provado em contêiner</strong>
          {niveis.desenho ? <>, <strong>{niveis.desenho} são desenho com teste estático</strong></> : null}, <strong>{niveis.documento} existem só como documento</strong> e{' '}
          <strong>{niveis.bloqueado} estão bloqueadas</strong>. <strong>{niveis.real} foram provadas em máquina real.</strong>
        </p>
        <p className="text-fd-muted-foreground mt-3 max-w-3xl text-sm leading-6">
          Contêiner mostra que o código roda e passa nos testes do laboratório. Não mostra desempenho nem comportamento em hardware real. Dado do ROADMAP{dataRoadmap ? ` de ${dataRoadmap}` : ''}.{' '}
          <Link className="text-fd-primary underline underline-offset-4" href="/estado">Estado e roteiro</Link>.
        </p>
      </section>

      <section className="bg-fd-card border-fd-border border-y" aria-labelledby="h-faq">
        <div className="mx-auto max-w-3xl px-6 py-16">
          <h2 id="h-faq" className="font-heading mb-6 text-3xl font-semibold tracking-tight md:text-4xl">Perguntas rápidas</h2>
          <div className="space-y-3">
            {perguntas.map(([q, r]) => (
              <details key={q} className="border-fd-border bg-fd-background group rounded-xl border p-4">
                <summary className="flex cursor-pointer list-none items-center justify-between gap-3 font-semibold">
                  {q}
                  <ChevronDown className="size-4 shrink-0 transition-transform group-open:rotate-180" aria-hidden />
                </summary>
                <p className="text-fd-muted-foreground mt-3 text-sm leading-6">{r}</p>
              </details>
            ))}
          </div>
          <p className="mt-4 text-sm"><Link className="text-fd-primary underline underline-offset-4" href="/faq">Todas as perguntas</Link></p>
        </div>
      </section>

      <section className="from-estacao/15 bg-gradient-to-t to-transparent" aria-labelledby="h-cta">
        <div className="mx-auto flex max-w-6xl flex-col items-start gap-6 px-6 py-16 md:flex-row md:items-center md:justify-between">
          <div className="max-w-2xl">
            <h2 id="h-cta" className="font-heading mb-3 text-3xl font-semibold tracking-tight">Teste e conte o que viu</h2>
            <p className="text-fd-muted-foreground text-sm leading-6">
              Não é um produto pronto para contratar. Não promete prazo, valores, ganho financeiro nem conformidade jurídica, e não indica parceria nem apoio de órgão. A Prefeitura de Betim é o ambiente de homologação, não um cliente.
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
  );
}
