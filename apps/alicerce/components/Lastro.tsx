import Link from 'next/link';
import { FileText, Gauge, Scale } from 'lucide-react';
import { dados, type Nivel } from '@/lib/dados';

const ROTULO_NIVEL: Record<Nivel, string> = {
  documento: 'Só documento',
  conteiner: 'Provado em contêiner',
  'maquina-real': 'Provado em máquina real',
  bloqueado: 'Bloqueado',
  outro: 'Ver o ROADMAP'
};

/** Etiqueta de estágio. O texto diz o nível, então a cor não carrega o sentido sozinha. */
export function NivelEtiqueta({ nivel }: { nivel: Nivel | null | undefined }) {
  if (!nivel) return null;
  const forte = nivel === 'conteiner' || nivel === 'maquina-real';
  return (
    <span
      className={`inline-flex items-center gap-1 rounded-full border px-2.5 py-0.5 text-xs font-semibold ${forte ? 'border-fd-primary text-fd-primary' : 'border-fd-border text-fd-muted-foreground border-dashed'}`}
    >
      <Gauge className="size-3" aria-hidden />
      {ROTULO_NIVEL[nivel]}
    </span>
  );
}

type LastroProps = {
  /** ids de spec, como `gestao/agente-beta` */
  specs?: string[];
  /** ids de ADR, como `servidores/dns-filtro-blocky` */
  adrs?: string[];
  /** caminhos de estudo no repositório, como `lab/antivirus/ESTUDO.md` */
  estudos?: string[];
  titulo?: string;
};

/** Mostra de onde vem uma afirmação (spec, decisão, estudo) e o estágio dela, lido dos dados do ROADMAP. */
export function Lastro({ specs = [], adrs = [], estudos = [], titulo = 'Lastro e estágio' }: LastroProps) {
  const linhasSpec = specs.map((id) => dados.specs.find((s) => s.id === id)).filter((s): s is NonNullable<typeof s> => Boolean(s));
  const linhasAdr = adrs.map((id) => dados.adrs.find((a) => `${a.dominio}/${a.slug}` === id)).filter((a): a is NonNullable<typeof a> => Boolean(a));
  const linhasEstudo = estudos.map((f) => dados.estudos.find((e) => e.fonte === f)).filter((e): e is NonNullable<typeof e> => Boolean(e));
  if (!linhasSpec.length && !linhasAdr.length && !linhasEstudo.length) return null;
  const primeiro = specs[0] ?? adrs[0] ?? estudos[0] ?? '';
  const nome = primeiro ? `${titulo}: ${primeiro.replace(/\.md$/, '')}` : titulo;
  const item = 'flex flex-wrap items-center gap-x-2 gap-y-1';
  const link = 'text-fd-primary underline underline-offset-4';
  return (
    <aside className="not-prose border-fd-border bg-fd-card my-6 rounded-xl border p-4 text-sm leading-6" aria-label={nome}>
      <p className="text-fd-muted-foreground mb-2 text-xs font-semibold tracking-wider uppercase">{titulo}</p>
      <ul className="space-y-2">
        {linhasSpec.map((s) => (
          <li key={s.id} className={item}>
            <FileText className="text-fd-muted-foreground size-4" aria-hidden />
            <Link className={link} href={s.rota}>{s.titulo}</Link>
            <NivelEtiqueta nivel={s.nivel} />
          </li>
        ))}
        {linhasAdr.map((a) => (
          <li key={a.rota} className={item}>
            <Scale className="text-fd-muted-foreground size-4" aria-hidden />
            <Link className={link} href={a.rota}>{a.titulo}</Link>
            <span className="text-fd-muted-foreground text-xs">{a.classe === 'proposto' ? 'Proposta. ' : ''}{a.status}</span>
          </li>
        ))}
        {linhasEstudo.map((e) => (
          <li key={e.rota} className={item}>
            <FileText className="text-fd-muted-foreground size-4" aria-hidden />
            <Link className={link} href={e.rota}>{e.titulo}</Link>
            <span className="text-fd-muted-foreground text-xs">estudo do repositório</span>
          </li>
        ))}
      </ul>
    </aside>
  );
}
