# Plano — estacao/edicoes-e-ambiente-grafico

## 1. Arquitetura

Uma base, quatro edições, um tema comum:

```
imagem da base (estacao/base-e-build)
  ├─ edição Lite  = sessão leve (Xfce ou LXQt, X11) + tema Beta + fontes + Chromium
  ├─ edição Comum = Plasma (Wayland; fallback X11 enquanto houver suporte) + tema Beta + fontes + Chromium
  └─ edição Escolar = desktop da Lite ou da Comum + perfil de laboratório + filtro de DNS mais restrito (sem desktop novo)
  └─ edição Workstation = imagem própria sobre o desktop da Comum (`estacao/edicao-workstation`)
perfil de uso (portaria, administrativo, arte, escola, saúde, quiosque) = configuração aplicada depois
```

### Diagrama das edições

```mermaid
flowchart TD
  BASE["Imagem da base"] --> LITE["Lite"]
  BASE --> COMUM["Comum"]
  LITE --- LD["Xfce ou LXQt, X11"]
  COMUM --- CD["Plasma, Wayland com fallback X11"]
  LITE -->|"desktop da Lite"| ESC["Escolar"]
  COMUM -->|"ou desktop da Comum"| ESC
  ESC --- ED["Perfil de laboratório e DNS mais restrito"]
  COMUM --> WK["Workstation"]
  WK --- WD["Imagem própria sobre o desktop da Comum"]
  TEMA["Tema Beta, fontes e Chromium"] -.-> LITE
  TEMA -.-> COMUM
  PERFIL["Perfil de uso aplicado depois"] -.-> ESC
```

- O tema Beta é um pacote de "look and feel" com layouts salvos (Clássico, Moderno). O mesmo conceito vale nas sessões de todas as edições.
- A edição é escolhida pelo instalador pelo hardware (regra em `estacao/instalador-e-provisionamento`).
- Fontes e regra de fontconfig vão em um pacote da Beta, `fonts-estacao-beta-metricas`, com dependência dos pacotes de fonte da base.
- O mecanismo de travar a interface (dconf, KDE Kiosk, chaves do Xfce) é aplicado por `estacao/politicas-da-estacao`.

## 2. Componentes escolhidos e licenças

| Componente | Papel | Licença |
|---|---|---|
| Xfce 4.20 | Candidato Lite (GTK, Orca, X11 estável) | GPL-2.0+ (conferir) |
| LXQt | Candidato Lite (Qt, mais leve em 88 <!-- evidencia: lab/resultados/rodada-1/de.jsonl media([sessao=lxqtm,navegador=nenhum].pss_usuario_kib)/1024=88 -->–122 MiB) | LGPL-2.1+ / GPL (conferir) |
| KDE Plasma 6 | Candidato Comum; layout tipo Windows por padrão; Kiosk | GPL/LGPL |
| Carlito, Caladea | Substitutas métricas de Calibri e Cambria | OFL-1.1 (Carlito); Caladea Apache-2.0 no Debian, OFL-1.1 no GitHub |
| Liberation 2.x, Croscore (Arimo, Tinos, Cousine) | Arial, Times New Roman, Courier New | OFL-1.1 |
| Taquoma, Springald (Zorin) | Tahoma, Trebuchet MS | OFL-1.1 |
| Hindoe UI, Fauxdana, Intos, Outfit Gothic, Smack Dab | Segoe UI, Verdana, Aptos, Century Gothic, Impact | Conferir uma a uma. Intos: OFL-1.1 em repositório de terceiro. Smack Dab: licença não declarada na API do GitHub |
| Zorin Exec Guard, tema CSS, barra de tarefas | Estudo e possível reuso | GPL-3.0+ (Exec Guard); GPL-2.0 (tema, barra, base de dados) |
| Chromium | Navegador da edição, cerca de 665 MiB <!-- evidencia: lab/resultados/rodada-1/de.jsonl ([sessao=xfce,navegador=chromium].pss_usuario_kib-[sessao=xfce,navegador=nenhum,rep=1].pss_usuario_kib)/1024=665~1 --> com 3 sites | BSD-3 e outras |
| Orca | Leitor de tela | LGPL-2.1+ |
| KDE Connect | Integração com celular no Plasma | GPL |

Não entra: Ubuntu, GNOME Shell com extensões de layout (quebram a cada versão), COSMIC como padrão, Zorin Pro, Core Fonts da Microsoft na ISO.

## 3. Contratos

- **Seleção de edição:** é do `estacao/instalador-e-provisionamento` (manifesto). Aqui só consta o piso de cada edição (R1, R2).
- **Políticas de interface:** esquema em `gestao/configuracao-como-codigo`, mecanismos em `estacao/politicas-da-estacao`.
- **Arquivos do plano:**
  - `/usr/share/fonts/estacao-beta/` e `/etc/fonts/conf.d/` com o mapa Microsoft para substituta;
  - `/usr/share/estacao-beta/layouts/` com os layouts Clássico e Moderno por desktop;
  - tabela de licenças das fontes em `docs/` ou no repositório do pacote, com URL da fonte, licença e sha256 de cada arquivo.
- **Medição:** o formato dos relatórios é de `laboratorio/laboratorio-e-benchmarks`.

## 4. Decisões

ADRs referenciadas: `docs/adr/estacao/edicoes-lite-comum-escolar.md` (substitui `duas-edicoes-lite-e-comum`), `docs/adr/estacao/fontes-metricas-livres.md`, `docs/adr/estacao/chromium-navegador-padrao.md`, `docs/adr/estacao/visual-inspirado-no-zorin.md` (proposto).

Escolhas locais:
1. **Padrão provisório para teste:** a combinação (a), Xfce na Lite e Plasma na Comum, é o primeiro candidato, porque a #60 mostra Xfce a 160 MiB <!-- evidencia: lab/resultados/rodada-1/de.jsonl media([sessao=xfce,navegador=nenhum].pss_usuario_kib)/1024=160~1 --> e LXQt a 88–122 MiB (diferença que não decide sozinha), e Xfce traz GTK, Orca e X11 estável. A decisão final sai do laboratório. A combinação (c), um ambiente só, reduz o QA pela metade e continua em teste.
2. **Escolar sem desktop novo.** A Escolar é configuração (perfil e DNS) sobre um desktop já testado, o que mantém o QA em dois ambientes gráficos no máximo.
3. **Sem terceiro desktop.** Com equipe mínima, cada desktop extra soma matriz própria de login, bloqueio de tela, política de navegador, impressão, leitor de tela e atualização.
4. **Fontes empacotadas como código.** A IA mantém o pacote e a regra de fontconfig. A pessoa aprova a licença de cada fonte.
5. **Reproduzir, não derivar.** O visual segue o plano (c) da #38: layouts, tema e detecção de `.exe` próprios, com código GPL do Zorin estudado sob a licença e sem a marca.
6. **Tema com nome e arte próprios.** Evita depender da política de marca do Zorin (que, segundo usuários, só permite uso não comercial).
7. **Conversa exploratória com o Zorin** é opcional e nunca é pré-requisito.

## 5. Riscos e mitigação

| Risco | Efeito | Mitigação |
|---|---|---|
| Medição da #60 foi em contêiner arm64 com Xvfb | Números absolutos não valem para máquina real | Repetir em x86-64 real (CA1, CA2) |
| LXQt não completou a sessão no contêiner ("LockScreenManager couldn't start") | Número de LXQt subestimado | Repetir com sessão completa |
| Plasma 6.8 sem sessão X11; relato de loop de falha do `kwin_wayland` em Ivy Bridge | Comum não inicia em GPU antiga | Testar `glxinfo`/`eglinfo` no instalador e cair para a Lite |
| NVIDIA 590 não atende Pascal | Driver errado | Ramo 580 ou `nouveau`, decidido pelo instalador |
| Fonte substituta com licença que não permite redistribuir | Risco jurídico | Só empacotar com licença conferida; parecer jurídico para Core Fonts |
| Tema quebra a cada versão do desktop | Custo de manutenção | Teste de CI com captura de tela por versão; um tema em dois desktops no máximo |
| Imitar o Windows em excesso | Risco de trade dress | Parecer jurídico antes do tema final |
| Orca com arestas em Wayland | Exclusão de usuário | Teste com usuário real; Lite com X11 |

## 6. Estratégia de teste

- **Laboratório:** RAM ociosa, tempo de login e RAM livre medidos em E1 (2 GB) e E2 (4 GB). Cada desktop candidato roda com Chromium (3 sites) e WordCraft.
- **OOM:** 8 horas de uso simulado em 2 GB, com `/proc/pressure/memory` e log do kernel.
- **Fontes:** `fc-match` por nome Microsoft. Teste de layout na régua de laboratório com o corpus de DOCX de prefeituras, com e sem as fontes. Os valores de comparação são 52% (sem) e 67% (com métricas).
- **Layout:** captura de tela por versão do desktop, comparada com a referência.
- **Acessibilidade:** roteiro com Orca, lupa e alto contraste em cada edição, incluindo o instalador.
- **Usabilidade:** N ≥ 10 servidores, três ambientes (Windows 10, Zorin 18.2 Core, protótipo Beta), medindo erros e tempo.
- **GPU:** matriz Intel (Ivy Bridge e posterior), AMD (GCN) e NVIDIA (Pascal e Turing em diante).
