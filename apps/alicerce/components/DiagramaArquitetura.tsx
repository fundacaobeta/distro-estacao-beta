// Diagrama escrito à mão em SVG, sem biblioteca. As cores vêm dos tokens do tema (claro e escuro).
const caixa = 'fill-fd-card stroke-fd-border';
const texto = 'fill-fd-foreground';
const suave = 'fill-fd-muted-foreground';

type Bloco = { x: number; titulo: string; linhas: string[] };

const meio: Bloco[] = [
  { x: 20, titulo: 'Identidade', linhas: ['Diretório (UCS ou Samba AD)', 'Keycloak: login único (SSO)'] },
  { x: 240, titulo: 'Gestão', linhas: ['BETA Control (Fleet Free)', 'Telemetria sem dado pessoal'] },
  { x: 460, titulo: 'Servidores', linhas: ['Dokploy, Workspace', 'Vaultwarden, DNS Blocky'] },
  { x: 680, titulo: 'Segurança', linhas: ['Wazuh 5, ClamAV', 'Cadeia de software assinada'] }
];

export function DiagramaArquitetura() {
  return (
    <figure className="not-prose my-6">
      <svg viewBox="0 0 900 430" role="img" aria-labelledby="diag-titulo diag-desc" className="h-auto w-full">
        <title id="diag-titulo">Como as peças do BETA Alicerce se ligam à Estação Beta</title>
        <desc id="diag-desc">
          No topo, as estações. No meio, quatro grupos de peças: identidade, gestão, servidores e segurança, cada um ligado às estações. Embaixo, o
          repositório do tenant, que define a configuração de todas as peças, e a Fundação Beta, que só recebe contagens agregadas.
        </desc>
        <defs>
          <marker id="seta" viewBox="0 0 10 10" refX="9" refY="5" markerWidth="7" markerHeight="7" orient="auto-start-reverse">
            <path d="M0 0 L10 5 L0 10 z" className="fill-fd-muted-foreground" />
          </marker>
        </defs>

        {/* ligações estações <-> peças */}
        {meio.map((b) => (
          <line key={`a-${b.titulo}`} x1="450" y1="100" x2={b.x + 100} y2="170" className="stroke-fd-muted-foreground" strokeWidth="1.5" markerEnd="url(#seta)" markerStart="url(#seta)" />
        ))}
        {/* ligações peças <- repositório do tenant */}
        {meio.map((b) => (
          <line key={`b-${b.titulo}`} x1={b.x + 100} y1="290" x2={b.x + 100} y2="330" className="stroke-fd-muted-foreground" strokeWidth="1.5" strokeDasharray="5 4" markerEnd="url(#seta)" />
        ))}

        <rect x="250" y="20" width="400" height="80" rx="10" className="fill-fd-primary/10 stroke-fd-primary" strokeWidth="2" />
        <text x="450" y="52" textAnchor="middle" className={`${texto} text-[18px] font-semibold`}>Estações</text>
        <text x="450" y="76" textAnchor="middle" className={`${suave} text-[14px]`}>Estação Beta (Linux) e Windows em convivência</text>

        {meio.map((b) => (
          <g key={b.titulo}>
            <rect x={b.x} y="170" width="200" height="120" rx="10" className={caixa} strokeWidth="1.5" />
            <text x={b.x + 100} y="202" textAnchor="middle" className={`${texto} text-[17px] font-semibold`}>{b.titulo}</text>
            {b.linhas.map((l, i) => (
              <text key={l} x={b.x + 100} y={232 + i * 24} textAnchor="middle" className={`${suave} text-[13px]`}>{l}</text>
            ))}
          </g>
        ))}

        <rect x="20" y="330" width="560" height="80" rx="10" className={caixa} strokeWidth="1.5" strokeDasharray="5 4" />
        <text x="300" y="362" textAnchor="middle" className={`${texto} text-[16px] font-semibold`}>Repositório do tenant (configuração como código)</text>
        <text x="300" y="386" textAnchor="middle" className={`${suave} text-[13px]`}>Pacote assinado. Define portes P, M e G e o que cada peça faz.</text>

        <rect x="620" y="330" width="260" height="80" rx="10" className={caixa} strokeWidth="1.5" />
        <text x="750" y="362" textAnchor="middle" className={`${texto} text-[16px] font-semibold`}>Fundação Beta</text>
        <text x="750" y="386" textAnchor="middle" className={`${suave} text-[13px]`}>Recebe só contagens agregadas</text>
      </svg>
      <figcaption className="text-fd-muted-foreground mt-2 text-sm leading-6">
        Setas cheias: troca de dados entre estações e peças. Setas tracejadas: configuração que desce do repositório do tenant. Nível de prova de cada peça:
        veja o estado do projeto.
      </figcaption>
    </figure>
  );
}
