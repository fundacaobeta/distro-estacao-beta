# Plano — estacao/instalador-e-provisionamento

## 1. Arquitetura

```
mídia única (ISO híbrida UEFI/BIOS, PXE/HTTP boot ou imagem de fábrica)
   |
   v
beta-probe   -> inventário de hardware (JSON)
beta-enroll  -> órgão e perfil (JSON): série, token/QR, DHCP, escolha manual
   |
   v
beta-plan    -> manifesto assinado: edição, perfil, drivers, disco, política
   |
   v
motor de instalação (instalador nativo da base ou Calamares ou bootc install)
   |
   v
primeiro boot: beta-firstboot -> ingresso (credencial temporária), certificados, políticas, enrolamento
   |
   v
perfil aplicado a partir do repositório do tenant; trocas posteriores pelo BETA Control
```

Fluxo em diagrama:

```mermaid
flowchart TD
  M["Mídia: ISO, PXE ou imagem de fábrica"] --> P["beta-probe: inventário de hardware"]
  M --> E["beta-enroll: órgão e perfil de uso"]
  P --> PL["beta-plan"]
  E --> PL
  PL -->|"hardware escolhe a edição"| MAN["Manifesto assinado"]
  MAN --> I["Motor de instalação"]
  I --> FB["Primeiro boot: beta-firstboot"]
  FB --> ING["Ingresso, certificados, políticas"]
  ING --> TEN["Perfil aplicado do repositório do tenant"]
  TEN --> CTL["Trocas depois: BETA Control"]
```

O `beta-probe`, o `beta-enroll` e o `beta-plan` são neutros quanto à base. Só o motor de instalação depende dela. Isso isola a Beta de uma troca de base e mantém a lógica de decisão testável em VM.

Fluxo OEM: a fábrica instala a imagem base e sela a máquina (sem usuário, sem rede, sem órgão). O primeiro boot no órgão roda o assistente.

Servidor de implantação local do órgão: PXE/HTTP boot, espelho de pacotes e imagens, cache, junto de DHCP e DNS. Serve também ao pendrive com a ISO autocontida.

## 2. Componentes escolhidos e licenças

| Componente | Papel | Licença | Observação |
|---|---|---|---|
| Instalador nativo da base (Subiquity, Anaconda WebUI, Agama ou Debian Installer) | Motor de instalação | Conforme a base | Preferido pelo "desenvolver o mínimo": só se gera o perfil. Calamares só se o nativo não aceitar o manifesto |
| Calamares (Codeberg, 3.4) | Alternativa com módulos próprios | GPL-3.0+ (conferir) | Mantém lógica nossa. Suporte a instalação sem interação: a verificar |
| `bootc install` e `bootc-image-builder` | ISO autocontida em base imutável | Apache-2.0/MIT (conferir) | Só se a base for imutável |
| `systemd-repart` e `mkosi` | Particionamento no primeiro boot e construção de imagem | LGPL-2.1+ | Peças de provisionamento, não substituem a interface |
| iPXE ou PXE do firmware | Boot por rede | GPL-2.0 (iPXE) | UEFI HTTP boot onde houver |
| `beta-probe`, `beta-enroll`, `beta-plan`, `beta-firstboot` | Lógica da Beta | A definir pela Fundação, aberta | Código novo mínimo, em linguagem já usada no repositório. Cada função usa `lscpu`, `/proc`, `/sys`, `glxinfo`, `vulkaninfo`, `mokutil` |
| DHCP e DNS do órgão | Localizar servidor de implantação | Conforme o serviço | Opção de site 128–254 (RFC 2132), gravada em `origem.dhcp_opcao`, ou DNS SRV |

Fora: Ubuntu ubuntu-desktop-provision como base do instalador (preso ao ecossistema Canonical e a Ubuntu, que saiu das candidatas por RAM).

## 3. Contratos

Este plano **define** o contrato de perfil de uso.

- **Perfil de uso** (`perfil`): identificador estável (`administrativo`, `portaria`, `arte`, `escola`, `saude`, `quiosque`), mais a referência ao pacote de configuração no repositório do tenant, versão e hash. O formato do repositório do tenant é de `gestao/configuracao-como-codigo`.
- **Manifesto de instalação** (assinado): `versao_manifesto`, `edicao`, `perfil`, `orgao`, `drivers[]`, `disco`, `politica_ref`, `gerado_em`, `assinatura`. Assinado por chave da Beta ou do tenant. Campos finais saem da implementação.
- **Inventário de hardware** (`beta-probe`): `ram_mb`, `nivel_cpu` (v1/v2/v3), `gpu` (driver, aceleração), `disco` (rotacional, tamanho), `tpm`, `firmware` (bios/uefi), `dmi`, `rede`.
- **Regra de seleção de edição:** uso escola ou laboratório leva à Escolar (desktop da Lite ou da Comum conforme o hardware). Nos demais usos, `ram < 4 GB` ou `cpu muito antiga` ou `sem GL por hardware` leva à Lite. O resto leva à Comum. Forçar edição exige token de perfil técnico e justificativa. O limiar de "CPU muito antiga" vem do laboratório.
- **Credencial de ingresso:** de uso único ou prazo curto. O contrato de login e ingresso é de `identidade/servidor-de-identidade`. Aqui só se consome.
- **Evento de troca de perfil:** vai à auditoria de `gestao/inventario-auditoria-lgpd`. Quem emite a ação é `gestao/beta-control-uem`.


### Contrato de entrega ao sistema instalado (protótipo de 16/12, #66)
- O motor instala a imagem com `bootc install to-disk`. Depois, `estacao/instalador/motor/entregar.sh` monta a implantação com `bootc install mount` e grava só os dados da instância: `/etc/estacao-beta/instalacao.json` (0644), o selo `instalacao.sha256` e `/var/lib/estacao-beta`.
- A política não é copiada na instalação. Ela vem na imagem, e a unidade `beta-firstboot.service` (em `sysinit.target.wants`) a aplica no primeiro boot depois de validar o selo. Um manifesto adulterado não aplica nada. Uma segunda execução também não faz nada.
- O firstboot valida o manifesto sem `jsonschema`, com um validador do subconjunto do esquema. Ele deu o mesmo veredito em mais de 500 mutações.
- O manifesto ganhou `hardware.gpu_tipo` (`integrada`, `dedicada` ou `desconhecida`) e `origem.dhcp_opcao`. O perfil de inventário é `beta.inventario.perfil/v1`.
- O selo detecta adulteração, mas não impede quem tem root de refazê-lo. Só a assinatura impede. Até ela existir, o firstboot recusa manifesto marcado `assinado`.
- Arquivos em `/usr` (ex.: `org.estacaobeta.policy` do polkit) precisam vir na imagem (`estacao/instalador/firstboot/Containerfile.trecho`). O firstboot lista o que faltar em `usr_pendente_na_imagem`.
- Workstation (R17): `decidir.workstation_atende` decide pela RAM nominal (regra `workstation_ram_nominal_min_gb`), pela GPU do perfil (`gpu_tipo` do manifesto) e por `sugerir_edicao_hardware == comum`. O manifesto fixa `edicao_desktop: comum` e os validadores (`validar.py`, firstboot) recusam outro valor. O firstboot e `motor/instalar.sh` passam `--perfil` ao `instalar.sh`; o preseed só registra a chamada num comentário, porque quem aplica a política é o firstboot. Achado: o firstboot ainda não passa `--perfil` na Escolar, então `escola-professor` e `escola-secretaria` recebem as travas de aluno por falha fechada; fica como pendência.
- Em aberto `[humano]`: o boot real (GRUB, composefs, SELinux, que pode exigir `restorecon` nos arquivos entregues), x86-64, AlmaLinux 10 e a ISO do Debian com o preseed (`motor/preseed.py`).

## 4. Decisões

ADRs referenciadas: `docs/adr/estacao/instalador-pergunta-o-uso.md`, `docs/adr/estacao/edicoes-lite-comum-escolar.md` (substitui `duas-edicoes-lite-e-comum`), `docs/adr/estacao/base-da-distro.md` (proposto), `docs/adr/gestao/tudo-como-codigo.md`.

Escolhas locais:
1. **Manifesto assinado como contrato central.** Evita refazer a lógica por motor e permite teste em VM. Aguarda a confirmação do dono (#10, P1).
2. **Motor: o instalador nativo da base com perfil gerado.** Atende "desenvolver o mínimo" e a equipe de 1 IA + 1–2 pessoas. Calamares só se o instalador nativo não aceitar o manifesto.
3. **Piloto técnico reduzido antes das ondas:** pendrive e PXE em um órgão, com uma máquina OEM. As ondas da homologação Alpha (prefeitura inteira, sorteadas e estratificadas por perfil de hardware) são de `estacao/base-e-build` e usam este instalador.
4. **Perfil é tabela de configuração, não de imagem.** Um perfil novo é um commit no repositório do tenant.
5. **Máquina selada genérica.** Evita estoque por órgão e segredo de órgão na fábrica.

## 5. Riscos e mitigação

| Risco | Efeito | Mitigação |
|---|---|---|
| Token ou QR vazado | Máquina estranha entra no órgão | Uso único, validade curta, revogação, auditoria |
| DHCP falso | Servidor de implantação malicioso | Manifesto assinado e verificação de assinatura antes de instalar |
| Série duplicada ou ruim em máquina barata | Perfil errado | Fallback por token e por escolha manual do técnico |
| Máquina sem Wi-Fi no primeiro boot | Instalação trava | Firmware na mídia |
| Motor de instalação muda com a base | Retrabalho | Decisão e manifesto são neutros; só o motor muda |
| BIOS legado sem PXE | Sem instalação em massa | Pendrive como fallback |
| Reaproveitar a imagem clonada com identidade igual | Duas máquinas com o mesmo ID | Identidade e segredos gerados no primeiro boot, nunca clonados |
| Instalador sem acessibilidade | Exclusão de usuário | Teste com leitor de tela do início ao fim |

## 6. Estratégia de teste

- **VMs com perfis de hardware simulados:** 2 GB, 3 GB, 4 GB, 8 GB, sem GL, com GL, HDD, SSD, BIOS e UEFI. Cada uma deve receber a edição esperada.
- **Instalação sem interação:** por pendrive e por PXE, com e sem rede.
- **Equivalência de perfil:** instalar o mesmo perfil por pergunta e por pré-cadastro e comparar o hash de configuração.
- **Modelo de ameaça:** testes de token vazado e reutilizado, DHCP falso, série duplicada e manifesto adulterado.
- **OEM:** máquina física selada concluindo o primeiro boot com credencial temporária.
- **Segredos:** varredura da ISO e do manifesto em CI por padrões de credencial.
- **Acessibilidade:** roteiro com leitor de tela, rodado por pessoa quando necessário.
- **Laboratório físico:** o limiar de CPU muito antiga é calibrado no inventário de `laboratorio/laboratorio-e-benchmarks`.
