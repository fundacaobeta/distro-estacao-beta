# Plano — estacao/base-e-build

## 1. Arquitetura

```
fontes versionadas (Containerfile ou receita live-build + lista de pacotes + repositório de sobreposição)
   |
   v
CI (GitHub Actions) -> constrói imagem OCI e ISO -> SBOM -> assinatura
   |
   v
registro OCI + repositório de pacotes assinado (canais: piloto, teste, estável)
   |
   v
espelho local por órgão (registro OCI e/ou APT) ou pendrive com a imagem
   |
   v
estação: atualiza pelo canal do tenant, mantém a versão anterior para rollback
```

A decisão da base muda só o bloco "constrói imagem" e o mecanismo de rollback na estação. O resto do desenho vale para as três famílias. O contrato de assinatura e SBOM pertence a `seguranca/cadeia-de-software-segura`. A escolha de canal por órgão vem do repositório do tenant, definido em `gestao/configuracao-como-codigo`.

Princípio de manutenção mínima (equipe de 1 IA + 1–2 pessoas): a IA mantém o pipeline e os testes. As pessoas aprovam releases, operam o laboratório físico e cuidam das chaves de assinatura.

## 2. Componentes escolhidos e licenças

| Componente | Papel | Licença | Observação |
|---|---|---|---|
| Debian 13 (finalista A) | Base tradicional, CPU v1, 2 GB com desktop leve, `fapolicyd` 1.3.4-1 no trixie | Contrato Social Debian; pacotes com licenças próprias | Segurança até 30/06/2030. Rollback por snapshot, não atômico |
| btrfs + snapper + grub-btrfs | Snapshots e rollback no Debian | GPL-2.0 (snapper); conferir grub-btrfs | Guias públicos para Debian 13 |
| ABRoot (Vanilla OS) | Spike de duas raízes com imagens OCI em Debian | GPL-3.0 | Só o mecanismo. Conferir LICENSE antes de qualquer fork |
| Fedora bootc (finalista B) | Imutável, CPU v1, SELinux, fapolicyd | Licenças do upstream Fedora | Ciclo de cerca de 13 meses (F44 até 02/06/2027). Sem Atomic oficial com Xfce/LXQt |
| AlmaLinux 10 Atomic, build v2 (finalista C) | Imutável com ciclo longo (até 2035) | Licenças do upstream Alma/EL | Piso Nehalem (2008). Desktops Atomic: GNOME, Plasma, COSMIC |
| `bootc` e `bootc-image-builder` | Instalar e atualizar a imagem OCI; ISO autocontida | Apache-2.0/MIT (conferir) | Só para finalistas imutáveis |
| Modelo ublue `image-template` / `atomic-respin-template` + `atomic-ci` | Fluxo pronto de Containerfile, CI e assinatura | Conferir LICENSE | Adotar o fluxo, não a distribuição |
| `cosign` | Assinatura de imagens | Apache-2.0 | O contrato é de `seguranca/cadeia-de-software-segura` |
| openSUSE Leap 16.1 imutável | Trilha curta, 5 máquinas | Licenças do upstream | Piso v2, sem bootc |

Fora: CentOS Stream 10, Ubuntu, Aeon/Kalpa, Vanilla OS inteiro, Endless OS inteiro (motivos em R1 da spec).

## 3. Contratos

- **Imagem publicada:** nome, digest, assinatura e SBOM por canal. Formato e verificação: ver `seguranca/cadeia-de-software-segura`.
- **Repositório do tenant** (canal de atualização por órgão, janela, versão fixada): ver `gestao/configuracao-como-codigo`. Esta spec só exige que a estação leia o canal.
- **Lista de pacotes substituídos:** arquivo `build/pacotes-substituidos.yaml` com `pacote`, `versao`, `dono`, `sla_cve_horas`, `teste`, `retirar_em`. Entrada sem dono ou sem data de retirada reprova a CI.
- **Perfil de uso:** não é parte da imagem. Contrato em `estacao/instalador-e-provisionamento`.
- **Inventário de laboratório:** formato e publicação em `laboratorio/laboratorio-e-benchmarks`.

## 4. Decisões

ADRs referenciadas:
- `docs/adr/estacao/base-da-distro.md` (proposto): finalistas e critério de laboratório.
- `docs/adr/estacao/imutavel-preferido.md` (Aceito (delegado)): imagem imutável por CI é preferida, dada a equipe mínima. As travas por `noexec` e `fapolicyd` valem em qualquer base.
- `docs/adr/produto/desenvolver-o-minimo.md`: derivada fina, fork só com gatilho.
- `docs/adr/produto/equipe-ia-e-comunidade.md` e `docs/adr/produto/custo-zero-de-licenca.md`.

Escolhas locais do plano:
1. **Derivada fina.** Debian (ou a base vencedora) sem fork, com repositório de sobreposição só para o necessário. O estimado de 3 a 5 pessoas da #50 não cabe na equipe. Por isso o plano evita kernel próprio, navegador próprio e qualquer pacote substituído sem medição que o justifique.
2. **A decisão vem do laboratório, não da preferência.** A preferência provisória da #2 é Debian, depois Alma, depois Fedora. O ADR `imutavel-preferido` empurra para o imutável. O laboratório decide.
3. **ABRoot como spike, não como compromisso.** Roda em 6 máquinas dos estratos de 2 e 4 GB. Se o laboratório escolher um imutável, o spike é descartado.
4. **Rebase anual do Fedora é custo de manutenção.** Entra nas horas-pessoa do critério de desempate.
5. **Decisão por classe de máquina.** A regra pode escolher bases diferentes por classe, mas só depois de o dono responder "uma base ou duas".

## 5. Riscos e mitigação

| Risco | Efeito | Mitigação |
|---|---|---|
| Pacote substituído sem acompanhar CVE | Falha em milhares de estações | Dono, SLA e teste por pacote; substituir o mínimo |
| Colisão entre repositório próprio e atualização do Debian | Quebra de atualização em órgão sem TI | Pinagem apt e teste de upgrade em CI a cada ponto do Debian |
| Nenhum imutável passa em 2 GB | Lite fica só em Debian ou só em 4 GB | Regra (b)/(c) de CA8; exceção com prazo para 2 GB |
| Driver de impressora não instala em raiz somente leitura | Edição de portaria quebrada | Servidor de impressão com IPP como padrão; driver na imagem como exceção |
| Rebase anual do Fedora para parque com pouca banda | Falha de atualização | Espelho local, rechunk de camadas, medir bytes |
| Chave de assinatura única | Perda de confiança | Custódia por pessoa `[humano]`, rotação em `seguranca/cadeia-de-software-segura` |
| Pessoa-chave indisponível | Release parado | Receita e runbook versionados para a IA operar; duas pessoas com acesso às chaves |

## 6. Estratégia de teste

- **Laboratório:** o cronograma e as métricas seguem `laboratorio/laboratorio-e-benchmarks`. Os critérios eliminatórios e classificatórios desta spec são os de CA2 a CA8.
- **CI:** build reproduzível duas vezes, verificação de assinatura e SBOM, `apt full-upgrade` (ou `bootc upgrade`) entre dois pontos da base em VM.
- **Offline:** máquina sem rota para a internet atualiza só pelo espelho e pelo pendrive.
- **Rollback:** 10 repetições por finalista, com corte de energia forçado (tomada controlada ou VM com poweroff abrupto).
- **Link ruim:** 2 Mbit/s e 5% de perda (a confirmar com o pior link real do parque, #53 pergunta 3).
- **Medição de números do parque:** `ld.so --help` para nível de CPU, `free` e `systemd-analyze` para RAM e boot.
