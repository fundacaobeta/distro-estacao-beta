# Rodada 1: matriz Wine (Fase 0)

**Resultado principal: não há resultado de Wine nesta rodada.** O Wine 11.0 estável (WineHQ, Debian 13, linux/amd64) não inicia na emulação amd64 do Docker Desktop em Mac arm64. Todos os `wineboot` abortam com `virtual.c:267: anon_mmap_fixed: Assertion '!((UINT_PTR)start & host_page_mask)' failed` (QEMU user-mode). O harness, a lista de aplicativos e os hashes estão prontos para rodar em x86 real (ou com a Rosetta ativada no Docker Desktop). Não alterei essa configuração do Docker.

Evidência: `resultados/rodada-1.jsonl` (8 linhas, uma por aplicativo). Esquema em `README.md`.

## Tabela

"Wine" é `inconclusivo_ambiente` em todos os baixados: o Wine não subiu, então nada se afirma sobre o aplicativo. A coluna "Degrau sugerido" usa só a existência de alternativa oficial (degrau 0 ou 1); onde não há, fica `indeterminado` até a rodada em x86.

| App | Versão | Fonte oficial | SHA-256 (calculado por nós) | Wine | Nativo Linux (degrau 0) | Web oficial (degrau 1) | Degrau sugerido |
|---|---|---|---|---|---|---|---|
| Receitanet | 1.32 | servicos.receita.fazenda.gov.br/publico/programas/receitanet/Receitanet-1.32-Assinado.exe | f62cc3b8127b55e5d09800594265b17d881f53b0992433e625821752f6324c1f | inconclusivo | Sim: JAR, .deb e .rpm oficiais | não verificado | nativo |
| IRPF 2026 | 1.5 | downloadirpf.receita.fazenda.gov.br/irpf/2026/irpf/arquivos/IRPF2026Win64v1.5.exe | 0468d81d347504c0a58e16bdb875d6c2259c1d7dbd85e36fff1a361cd521c958 | inconclusivo | Sim: `.sh.bin` Linux x86_64 e ZIP Java | não verificado | nativo |
| SPED Contábil (ECD) | 10.4.1 | servicos.receita.fazenda.gov.br/publico/programas/Sped/SpedContabil/SPEDContabil_w64-10.4.1.exe | 6b8d05d4643831c261ed914feaac819e0dd80c5ae36fa223a894d4ee09936242 | inconclusivo | Sim: `.sh` Linux x86_64 | não verificado | nativo |
| SPED ECF | 12.2.9 | servicos.receita.fazenda.gov.br/publico/programas/Sped/ECF/SpedEcf_w64-12.2.9.exe | 9e404bb9f98b3148735176c9f3b56c73439cc5065f6e919252bb1e9ac7f38d1d | inconclusivo | Sim: `.sh` Linux x86_64 | não verificado | nativo |
| DMED 2026 | 1.1 | servicos.receita.fazenda.gov.br/publico/programas/Dmed/2026/Dmed2026Win64v1.1.exe | b2d99af0ec0e74a925d53360ff2d3996d51bd54ec6b0924192fe4c6c27036430 | inconclusivo | Sim: `.sh` Linux x86_64 | não verificado | nativo |
| DCTF Mensal (PGD) | 3.9 | servicos.receita.fazenda.gov.br/publico/programas/dctf-pgd/dctfmensalv3-9.exe | 2ff505f58c8ea50a3a7c40b586409181276a1fb0c7408f3a4cd127b6a6ec6df4 | inconclusivo | Não encontrado na página oficial | DCTFWeb no e-CAC (exige certificado) | web |
| ReceitanetBX-Serviço | 1.10.0 | servicos.receita.fazenda.gov.br/publico/programas/ReceitanetBX/Servicos/ReceitanetBX-Servico-1.10.0-x64.exe | 1a798c1afc3d653994c83dacec76e2c1267eba22b50f30ffb7bf4549b28d0d71 | inconclusivo | Não (página lista só Windows; exclusivo de conveniadas) | não verificado | indeterminado |
| SEFIP | 8.4 | caixa.gov.br/Downloads/fgts-sefip-grf/Instalador_SEFIP_8_4_171022.zip | não baixado (HTTP 429 em duas tentativas) | não testado | Não | FGTS Digital (substitui a GFIP, a confirmar escopo) | web |

Observações:
- Nenhuma das páginas oficiais publica SHA-256 (`sha256_publicado: null`). O hash é o do arquivo baixado em 2026-12-15 por HTTPS do domínio oficial. O Receitanet `-Assinado.exe` e os demais `.exe` não tiveram a assinatura de código verificada nesta rodada.
- URLs de Linux foram conferidas com `HEAD` (HTTP 200): Receitanet (jar e deb), IRPF, ECD, ECF, DMED. Os binários nativos **não foram executados**. Uma tentativa com o `Receitanet-1.32.jar` (sha256 930375ab...5203f6) mostrou que é um instalador IzPack que exige `xterm` para elevar privilégio; a JRE da imagem é headless, então não vale como teste de degrau 0.
- Os instaladores `.exe` da Receita para Windows costumam embutir JRE (Java). O motivo de Wine ser a opção só aparece quando o nativo Linux falhar, já que a escada manda subir apenas nesse caso.
- Candidatos **não obtidos** (sem download direto verificável de fonte oficial a partir deste ambiente):
  - PJeOffice Pro: `pje-office.pje.jus.br` devolve 403 (AccessDenied) e `pjeoffice.trf3.jus.br` só mostra a documentação. Existe versão Linux oficial (a confirmar).
  - Assinador SERPRO: `assinador.serpro.gov.br` não resolveu.
  - SafeNet Authentication Client e GD Starsign (Burti): sem link público direto de fabricante acessível; geralmente vêm de portais de autoridades certificadoras. Exigem token físico, que este laboratório não tem. Pertencem a `aplicativos/certificados-e-assinatura`.
  - e-SUS APS PEC 5.3.26 e CDS 3.2.29: a página oficial lista `.jar` Win64/Linux64 e `.exe`, mas os links respondem 404 (nginx) em 2026-12-15, inclusive o `Linux64.jar`. O PEC tem versão Linux oficial (degrau 0).
  - SIOPS, SIOPE, SICONFI, Educacenso: são portais web (degrau 1) sem cliente Windows localizado. Fica para a matriz de portais (#34).

## Limites desta rodada
- Emulação amd64 em Mac arm64 impede o Wine de subir (acima). Mesmo se subisse, ela seria lenta, e os tempos medidos não valem como referência de hardware real.
- Sem GPU, sem token ou leitor físico, sem rede dentro do contêiner (`--network none`). Aplicativos que dependem de serviço da Receita só podem ser testados até a tela de abertura.
- "Abriu janela" mede janela visível no Xvfb, não uma tarefa real. Pela R7 da spec, "funciona" só vale com roteiro de tarefa real, que falta para todos.
- Uma máquina de teste, uma versão de Wine. A spec (CA2) pede 3 máquinas (4 GB, 8 GB e nova).

## O que falta
1. [humano] Rodar `./rodar.sh --rodada 2` em uma máquina x86-64 real com Docker (ou ativar a Rosetta no Docker Desktop do Mac) e substituir esta tabela.
2. Obter SEFIP mais tarde (429) e localizar links oficiais de PJeOffice e Assinador SERPRO.
3. Escrever o roteiro de tarefa real por aplicativo (R7).
