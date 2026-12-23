# Plano — gestao/configuracao-como-codigo

## 1. Arquitetura

```
 Pessoa técnica ──────────────► PR no repo do tenant ◄── bot do painel (só abre PR)
 Órgão sem TI ─► formulário ──┘            │
                                           ▼
                CI portável (scripts): validar esquema → regras de trava → renderizar →
                testar → empacotar → assinar (chave do tenant) → publicar no canal
                   │ GitHub Actions  |  Forgejo/GitLab Actions (mesmos scripts)
                   ▼
   Espelho HTTP do órgão/consórcio:  canais/{dev,piloto,estavel}  → ponteiro para hash
                   │
        ┌──────────┴───────────┐
        ▼                      ▼
 Estação: agente de pull   Servidores: pull do mesmo pacote + OpenTofu por pipeline
 (timer systemd)           (módulos da edição servidor, `tofu plan`/`apply` aprovado)
        │
        └─► relato (hash aplicado, itens alterados, falhas) → painel UEM / log do tenant
```

Em diagrama:

```mermaid
flowchart TD
  NUC["Núcleo da Fundação (tag assinada)"] --> REPO
  TEC["Pessoa técnica"] --> REPO["Repositório do tenant"]
  FORM["Órgão sem TI: formulário"] --> PR
  PAIN["Painel (bot só abre PR)"] --> PR
  TEC --> PR["Pull request"]
  PR --> CI["CI: validar, regras de trava, renderizar, testar"]
  REPO --> CI
  CI --> ASS["Empacotar e assinar com a chave do tenant"]
  ASS --> ESP["Espelho HTTP: canais dev, piloto, estável"]
  ESP --> EST["Estação: agente de pull"]
  ESP --> SRV["Servidores: pull e OpenTofu aprovado"]
  EST -->|"relato do hash aplicado"| UEM["Painel UEM ou log do tenant"]
```

- **Git é a verdade humana, o pacote assinado é a verdade da máquina** (#43, princípio 1). A imagem muda pouco e a configuração muda sempre. Regra de corte: o que protege o sistema contra o próprio usuário ou exige recompilar (Secure Boot, kernel, pacotes base) fica na imagem. O que varia por órgão ou secretaria fica no pacote.
- **Destino por alvo.** Estações: pull de pacote assinado. Servidores: pull do mesmo pacote mais OpenTofu por pipeline a partir de um bastion do consórcio. Infraestrutura (VMs, DNS, Workers e Access, Keycloak): push por pipeline com `plan` no pull request e `apply` aprovado (#44).
- **Camadas e travas.** A combinação das camadas ocorre na validação, antes de existir pacote. Uma trava só é reforçada.
- **Editar pelo painel ou pelo Git** levam ao mesmo pull request, ao mesmo esquema e à mesma revisão (#46).
- **Equipe mínima.** Um agente de IA escreve e mantém o esquema, os renderizadores, o agente de pull e os módulos. As pessoas aprovam, guardam chaves e falam com os órgãos. Cada ferramenta foi escolhida pela menor manutenção.

## 2. Componentes escolhidos e licenças

| Componente | Função | Licença | Manutenção |
|---|---|---|---|
| Git + forja (GitHub padrão; Forgejo, GitLab ou Gitea opcional) | Repositório, PR, proteção de branch | Git: GPL-2.0. Forgejo: GPL-3.0+. GitHub: serviço | Baixa |
| CUE (candidato) | Esquema e unificação das camadas | Apache-2.0 | Média, para a equipe da Fundação |
| JSON Schema + Conftest (alternativa) | Validação mais regras Rego de trava | Apache-2.0 (Conftest, OPA) | Média. A segurança depende das regras Rego |
| Ansible (`ansible-core`, modo local) | Aplicar o pacote na máquina | GPL-3.0 | Média. Pico de RAM a medir |
| systemd timer | Disparo do agente de pull | LGPL-2.1+ | Baixa |
| Agente de pull da Beta (script pequeno) | Buscar, verificar, simular, aplicar, voltar, relatar | A definir pela política de licenças (AGPL-3.0 ou GPL-3.0 proposta) | Média. Código novo, o único desta spec |
| Ferramenta de assinatura (a de `seguranca/cadeia-de-software-segura`) | Assinar e verificar pacote com chave Ed25519 | Livre | Baixa |
| SOPS + age | Segredos cifrados no repositório | MPL-2.0 / BSD-3 | Baixa |
| OpenBao (opcional) | Cofre com segredos dinâmicos e PKI | MPL-2.0 | Alta. Só se o órgão ou o consórcio já operar |
| OpenTofu | Módulos da infraestrutura (1.0) | MPL-2.0 | Média |
| keycloak-config-cli | Aplicar o realm declarativo | Apache-2.0 | Baixa |
| Conftest/OPA | Política sobre YAML, JSON e planos | Apache-2.0 | Baixa |
| gitleaks ou trufflehog | Varredura de segredo no pacote e no PR | MIT / AGPL-3.0 | Baixa |
| Molecule + Testinfra (ou goss) | Testes de papel e de estado | MIT / Apache-2.0 | Baixa |
| Atlantis ou script de CI | Comentário de plano no PR | Apache-2.0 | Baixa |
| Issue forms + bot (piloto do painel) | Pedido estruturado vira PR | Do GitHub e do Forgejo; bot próprio pequeno | Baixa a média |

Não entram: Terraform (BSL), Salt, Foreman, Uyuni e Landscape como fonte de verdade (guardam o estado fora do Git), Flux e Argo CD, Fleet Premium. Assinatura por Sigstore público (keyless) não entra, para não gravar metadados de órgãos num log público.

## 3. Contratos (esta spec é a dona)

Versão: `beta.tenant/v1`. Mudança incompatível cria `v2` e ferramenta de migração.

### 3.1 Repositório do tenant

```
tenant-<slug>/
├── tenant.yaml                 # órgão: identidade, topologia, apps, backup, uem
├── nucleo.lock                 # versão (tag assinada) e hash do núcleo Beta; PR de bot
├── secretarias/<slug>.yaml     # perfil, navegador, grupos, impressoras
├── maquinas/inventario.yaml    # serial/MAC → secretaria, sala, função
├── excecoes/<nome>.yaml        # justificativa, dono, vencimento
├── segredos/*.sops.yaml        # cifrado com age (classe A)
├── CODEOWNERS
├── scripts/                    # validar.sh, renderizar.sh, empacotar.sh, assinar.sh, publicar.sh
└── .github/workflows/ | .forgejo/workflows/   # só chamam scripts/
```

Os scripts ficam no núcleo e o tenant os herda pela versão fixada. As workflows só os invocam, e por isso a lógica não depende de GitHub (ADR `gestao/git-github-ou-git-da-prefeitura`).

### 3.2 `tenant.yaml`

```yaml
esquema: beta.tenant/v1
nucleo: { versao: "1.0.0", canal: piloto }      # dev | piloto | estavel
orgao: prefeitura-exemplo
ibge: "3550308"
esfera: municipal                                # municipal | estadual | federal
uf: SP
consorcio: consorcio-exemplo-sp                  # opcional
porte: P                                         # P | M | G
topologia: hibrida                               # local | nuvem | hibrida | consorcio
dominio: exemplo.sp.gov.br
git: { forja: github }                           # github | forgejo | gitlab | gitea
identidade: { ... }                              # bloco definido em identidade/servidor-de-identidade
navegador: { base: chromium, sites_liberados: [] }   # ADR estacao/chromium-navegador-padrao
secretarias:
  saude:    { perfil: saude,    grupo: sec-saude }
  educacao: { perfil: educacao, grupo: sec-educacao }
apps: [glpi, nextcloud]
uem: { painel: fleet-free, wazuh: false }        # detalhes em gestao/beta-control-uem
cloudflare: { workers: [], access: false }       # somente Workers e Access
backup: { destino: "s3://…", retencao_dias: 30 }
travas: { usb: bloquear-por-padrao, sudo_local: nao }   # só reforça. usb: o USBGuard bloqueia o que não é aprovado; armazenamento entra só leitura (D23)
```

Regras entre campos (aplicadas na validação): `porte: P` não pode desligar backup; `identidade.aplicacao.govbr.habilitar` exige Keycloak (sempre ligado); `travas` só aceita valores igual ou mais rígidos que os do núcleo; `cloudflare` só aceita Workers e Access; `nucleo.versao` existe como tag assinada. Cada campo tem `descricao`, `impacto` e `risco` (`baixo` ou `alto`) no esquema, usados pelo painel e pelas regras de aprovação.

### 3.3 Camadas e combinação

`núcleo → esfera/estado → consórcio → órgão → secretaria → máquina`. A dimensão **usuário** é ortogonal e vem dos grupos do diretório (`identidade/servidor-de-identidade`, vocabulário `beta-*` e `sec-*`). O pacote só diz "grupo X recebe perfil Y".

Cada campo é `padrao` ou `trava` no esquema do núcleo. A combinação usa CUE (unificação: conflito vira erro). Se a PoC mostrar mensagens de erro ruins, a alternativa é YAML com sobreposição mais regras Rego de trava.

### 3.4 Pacote assinado

- **Formato:** `pacote-<hash>.tar.zst` com `manifest.json` (hash por arquivo, versão do núcleo, versão do esquema, SBOM dos artefatos, data de validade, `tenant`) e assinatura separada `pacote-<hash>.sig`. Publicável em espelho HTTP estático, sem servidor especial, a partir de qualquer forja.
- **Canais:** `canais/<canal>.json` com o hash apontado e a assinatura do ponteiro. Promover é mover o ponteiro, nunca reconstruir.
- **Cadeia de confiança:** chave pública da Fundação embutida na imagem → chave do tenant (autorização assinada pela Fundação, com validade e `tenant`) → pacote e ponteiro de canal. A estação só aceita chave autorizada para o seu `tenant`.
- **Revogação e validade curta:** lista de revogação assinada, estilo TUF, com validade curta. A máquina offline por muito tempo busca primeiro os metadados de confiança e depois o pacote.
- **O pacote não contém segredo.**

**Formato e regras da assinatura (prototipado em `config/assinatura/`, ver [gestao/assinatura-minisign-e-segredos-age](../../../adr/gestao/assinatura-minisign-e-segredos-age.md)):**
- Assinatura `.minisig` (minisign, Ed25519). O tenant só vale com uma **autorização** assinada pela Fundação, e a **lista de revogação** tem `serial` monotônico e comentário assinado que amarra tenant e hash ou canal.
- O **ponteiro do canal** só avança (`emitido_em`) e tem `valido_ate`. Rollback é um ponteiro novo apontando para o hash antigo. Sem `valido_ate`, um espelho malicioso congelaria a estação até o `valido_ate` do pacote.
- O núcleo usa tag `v<versao>`, verificada com `git tag -v` contra o `allowed_signers` da Fundação presente na imagem.
- **Lacunas conhecidas:** o agente de pull de referência não retira um pacote já aplicado que uma revogação nova proíba (só recusa os próximos), e o esquema do tenant ainda não tem nome legível do órgão, ID e URL do tema do Chromium, proxy, modo de aplicar `sites_bloqueados`, domínio hospedado do Google nem o bloco `dns`.

### 3.5 Agente de pull (ciclo)

1. Disparo: boot, a cada N horas com atraso aleatório, e login. N e o atraso são parâmetros (proposta: 1 h, validar).
2. Busca do ponteiro do canal e do pacote só se o hash mudou.
3. Verificação da assinatura e da validade contra a chave embutida. Sem assinatura válida, não aplica e alerta.
4. Simulação (`--check`). Se a mudança apagar mais de X itens ou tocar uma trava, para e pede aprovação.
5. Aplicação idempotente em ordem fixa: certificados → rede e proxy → pacotes → dconf, polkit, sudoers, regras de dispositivos, firewall → navegador → serviços.
6. Verificação de saúde (serviços essenciais, login ainda funciona). Se falhar, volta ao pacote anterior.
7. Relato do hash aplicado, dos itens alterados, das falhas e da hora, sem nome de usuário.

Classes por item: `impedir` (dconf lock, política gerenciada em diretório não gravável, polkit negado), `reverter`, `alertar`. Máquina offline guarda o último pacote bom. Rollback de configuração é voltar o ponteiro do canal, e o plano guarda os últimos N pacotes (N inicial 5, validar).

### 3.6 Canais, ondas e promoção

`dev` (VMs efêmeras e máquinas da Fundação), `piloto` (1 a 3 órgãos voluntários), `estavel` (5%, 25%, 100%, com pausa automática se a falha passar de um limite, proposta de 2%, validar). Promoção `dev → piloto` por testes verdes e saúde. `piloto → estavel` exige aprovação humana registrada.

### 3.7 Segredos e custódia

| Classe | Exemplo | Onde mora | Quem lê |
|---|---|---|---|
| A, configuração do órgão | Token do Cloudflare, senha do admin do Keycloak, credencial de backup | `segredos/*.sops.yaml`, cifrado com age. Chave de decifrar no runner do CI e cópia sob guarda dupla ou no cofre do consórcio | Runner do tenant |
| B, máquina | OTP de ingresso, senha da conta de emergência, certificado | Emitido por máquina (cofre do tenant ou FreeIPA/UCS) | A própria máquina, uma vez |
| C, infraestrutura | State do OpenTofu, chaves de backup | State remoto cifrado, uma chave por state | Runner e poucas pessoas |
| D, cadeia de entrega | Chaves de assinatura da Fundação e dos tenants | Chave privada offline, em mídia guardada por duas pessoas, ou em token de hardware barato [humano] | Só o pipeline de release, com aprovação |

A chave age de cada tenant tem cópia sob guarda dupla. O renderizador falha se achar padrão de segredo no resultado.

### 3.8 Módulos OpenTofu da edição servidor (1.0)

Raiz: `modulos/` no núcleo, com versão semântica. Cada tenant fixa a versão do módulo. Módulos: `identidade` (variantes `ucs` e `samba-ad`), `aplicacao` (Dokploy), `rede-dns`, `cloudflare` (Workers e Access), `backup`, `uem`, e `legado-ad|legado-ldap|legado-web` para adotar o que já existe.

- Entrada: o `tenant.yaml` renderizado em `tfvars`.
- State remoto cifrado, separado por tenant, em backend compatível com S3 definido por `servidores/servidor-de-aplicacao`.
- Pipeline: `plan` automático no PR, `apply` aprovado, `plan` agendado diário para deriva. Execução em runner da Fundação ou do consórcio, nunca no notebook.
- OpenTofu não tem "desfazer". O rollback de infraestrutura é aplicar o commit anterior, e para dados vale o backup.

### 3.9 Painel e bot

- Piloto: formulários de issue (GitHub e Forgejo) com campos gerados do esquema, e um bot que valida e abre o PR. Painel próprio só depois.
- O bot tem permissão só de abrir PR no repositório do tenant, não faz merge, não lê segredos, token por instalação, rotação trimestral.
- O commit sai assinado pelo bot com o trailer `Solicitado-por:` da pessoa autenticada pelo Keycloak (D27, delegada: `gestao/commits-do-painel-assinados-por-bot`). A aprovação humana fica no PR.
- Cartões iniciais (risco baixo ou médio): liberar ou bloquear site, papel de parede e energia, pedir software do catálogo, nova máquina. Trava e exceção de USB têm risco alto e exigem dois aprovadores.
- O painel traduz diff e plano em português a partir de `descricao` e `impacto` do esquema. Quando não souber explicar, mostra o diff bruto e marca "requer revisão técnica".

### 3.10 Auditoria

Cadeia: pedido → PR → commit assinado → pacote (hash, assinatura, SBOM) → promoção → relato da máquina → eventos locais. Log imutável fora do Git para eventos relevantes (armazenamento com retenção sem alteração). O relato da máquina identifica a máquina e a secretaria, não a pessoa. Prazos de retenção e acesso estão em `gestao/inventario-auditoria-lgpd`.

## 4. Decisões

ADRs referenciadas:

- `gestao/tudo-como-codigo`: configuração como código, camadas e tenant.
- `gestao/git-github-ou-git-da-prefeitura`: GitHub padrão, Git da prefeitura opcional. Consequências adotadas: scripts portáveis, pacote publicável por qualquer forja, núcleo por tag assinada, teste de migração, painel falando com no mínimo GitHub e Forgejo.
- `gestao/opentofu-em-vez-de-terraform`: OpenTofu.
- `gestao/beta-control-uem-multiplataforma`: o painel UEM consome o relato do agente.
- `servidores/cloudflare-somente-workers-e-access`: módulo `cloudflare` limitado.
- `estacao/chromium-navegador-padrao`, `estacao/imutavel-preferido`, `estacao/nenhuma-instalacao-sem-ti`.
- `produto/custo-zero-de-licenca`, `produto/desenvolver-o-minimo`, `produto/equipe-ia-e-comunidade`.

Escolhas locais:

- **L1.** Um repositório por tenant, criado de modelo. Permissão, auditoria e histórico por órgão ficam naturais, e o órgão pode levar o repositório. A atualização do núcleo em muitos repositórios é feita por bot (PR).
- **L2.** Os módulos OpenTofu entram na 1.0 (decisão do dono), junto com a edição servidor.
- **L3.** Pacote em tarball e espelho HTTP. OCI fica para depois. Justificativa: menor manutenção e funciona offline e em rede lenta.
- **L4.** Chaves próprias, guardadas offline. HSM e KMS pagos ficam fora (custo zero). O custo operacional é uma cerimônia de geração e rotação feita por duas pessoas [humano].
- **L5.** Agente de pull em duas camadas: um script pequeno (verificar, baixar, voltar, relatar) e `ansible-core` em modo local para aplicar. Se o pico de RAM em 2 GB for ruim, o motor de aplicação é trocado por binário menor, sem mudar o contrato do pacote.
- **L6.** CUE para o esquema, sujeito à PoC.
- **L7.** Reação padrão à alteração local: impedir na origem quando possível, reverter e alertar nos demais (sugestão de #44, P2, sem decisão).
- **L8.** Aprovação: dois aprovadores para trava, identidade, rede e segredo, e um para baixo risco (sugestão de #45, P3).
- **L9.** Rollback de segurança usa lista de versões proibidas.

## 5. Riscos e mitigação

| Risco | Mitigação |
|---|---|
| Quem controla o Git e as chaves controla as estações | Cadeia de duas chaves, chave do tenant só assina o próprio órgão, dois olhos, branch protegida, log imutável |
| Perda da chave da Fundação | Guarda dupla, cópia offline, procedimento de rotação e de reemissão de autorização testado |
| GitOps declarativo apaga recurso por omissão (lição do Fleet) | Simulação obrigatória no PR e trava contra exclusão em massa (limite X) |
| CUE é pouco conhecido pela comunidade | Mensagens de erro em português, painel esconde a sintaxe, alternativa JSON Schema mais Conftest |
| Agente com `ansible-core` pesa em 2 GB | Medir (CA17), limites de systemd, motor substituível |
| Pacote antigo reintroduz vulnerabilidade | Lista de versões proibidas e validade curta do pacote |
| Máquina offline não recebe revogação | Validade curta dos metadados, busca de metadados antes do pacote, procedimento testado |
| Pico de rede quando muitas máquinas voltam das férias | Atraso aleatório, ondas, limite de tamanho do pacote, espelho local |
| Repositório público expõe topologia | Repositório do tenant privado por padrão (a decidir). Segredo sempre cifrado |
| Dependência do GitHub | Scripts portáveis, teste de migração, Forgejo como segunda forja |
| Muitos repositórios para operar | Bot de atualização do núcleo, relatório de núcleo desatualizado, consórcio |
| Bot que assina em nome de pessoa fere a regra de autoria | Confirmação do dono (pergunta 6), trailer `Solicitado-por` (D27, `gestao/commits-do-painel-assinados-por-bot`), aprovação humana registrada |
| Módulos OpenTofu dependem de providers comunitários (Keycloak, Proxmox) | Versões fixadas, teste em libvirt, módulos por fornecedor, API por HTTP onde faltar provider (Dokploy) |

## 6. Estratégia de teste

1. **Estáticos (no PR):** validação do esquema, regras de trava (CUE ou Conftest), `plan` do OpenTofu, ansible-lint, yamllint, shellcheck, varredura de segredo, teste de reprodutibilidade (mesma entrada, mesmos bytes).
2. **Unidade de papel:** Molecule e Testinfra para cada papel (dconf, regras de dispositivo, navegador, ingresso).
3. **VM efêmera de ponta a ponta:** imagem real, tenant de teste, servidor de domínio de teste. Cobre kernel, polkit, sessão gráfica e login.
4. **Teste de assinatura:** pacote do próprio tenant, de outro tenant, adulterado e expirado.
5. **Teste de forja:** a mesma pipeline em GitHub Actions e em Forgejo local, mais migração por `--mirror`.
6. **Módulos OpenTofu:** `apply`, `destroy` e `plan` de deriva em libvirt, para cada módulo e para os 3 tenants de exemplo.
7. **Segurança funcional por release:** tentativa automatizada de burlar uma trava (instalar pacote, abrir configuração bloqueada do navegador, ligar dispositivo USB não permitido).
8. **Piloto real:** canal `piloto` com 1 a 3 órgãos [humano].
