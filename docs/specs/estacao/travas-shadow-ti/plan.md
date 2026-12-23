# Plano — estacao/travas-shadow-ti

## 1. Arquitetura

Camadas em profundidade, da prevenção à detecção:

```
boot:        firmware (senha, boot restrito, Secure Boot onde houver) + LUKS + imagem assinada
sistema:     sem sudo local; polkit por ação com registro; MAC (SELinux ou AppArmor)
execução:    noexec em /home, /tmp, /var/tmp + fapolicyd (allowlist)
instalação:  Flatpak de sistema só do remote fixo da Beta; repositório aprovado assinado, com SBOM
dispositivos: USBGuard (bloquear por padrão)
rede:        nftables local; saída 53/853 só dos resolvedores do órgão; DoH desligado no navegador
detecção:    eventos de cada trava -> coletor neutro: BETA Agente na Comum (journal e `audit.log`) até a T3, Wazuh no servidor e na estação só onde o perfil de risco pedir, sem passar de 2 residentes (`gestao/limite-de-dois-agentes-residentes`); inventário único (osquery ou syscollector)
exceção:     política com prazo no repositório do tenant, evento próprio
```

```mermaid
flowchart TD
  B["Boot: senha de firmware, Secure Boot, LUKS, imagem assinada"] --> S["Sistema: sem sudo local, polkit por ação, MAC"]
  S --> X["Execução: noexec e fapolicyd"]
  X --> I["Instalação: Flatpak do remote fixo da Beta"]
  I --> D["Dispositivos: USBGuard"]
  D --> R["Rede: nftables, DNS só do órgão"]
  B -.->|"evento ao negar"| DET["Coletor: BETA Agente ou Wazuh"]
  S -.-> DET
  X -.-> DET
  I -.-> DET
  D -.-> DET
  R -.-> DET
  EXC["Exceção com prazo no repositório do tenant"] -.-> DET
```

Cada camada gera evento ao negar. O evento é entregue ao coletor de `seguranca/deteccao-e-resposta`.

## 2. Componentes escolhidos e licenças

| Componente | Papel | Licença | Observação |
|---|---|---|---|
| `noexec` (opção de montagem) | Barra AppImage e binário solto | Parte do kernel (GPL-2.0) | Qualquer base. Medir efeito em Wine, Python, Electron |
| `fapolicyd` | Allowlist de execução | GPL-3.0+ | Debian 13: 1.3.4-1. Backend dpkg a validar. Nativo em Fedora, Alma e Leap |
| SELinux ou AppArmor | MAC | GPL | SELinux enforcing nas famílias Fedora, Alma e Leap. AppArmor padrão no Debian |
| polkit | Bloquear Flatpak de sistema e dar elevação por ação | LGPL-2.1+ | Regras em `/etc/polkit-1/rules.d/` |
| Flatpak (remote fixo) | Entrega de apps aprovados | LGPL-2.1+ | Remote da Beta, assinado |
| USBGuard | Controle de USB | GPL-2.0+ | Regras em ordem; primeira que casa decide |
| nftables | Firewall local | GPL-2.0 | Saída 53/853 restrita |
| Wazuh (servidor; agente na estação só onde o perfil de risco pedir, dentro do limite de 2 residentes) | Eventos de segurança | GPL-2.0 (agente) | Cerca de 26 MB de PSS <!-- evidencia: lab/resultados/rodada-1/agentes.jsonl media([*].wazuh_pss_kib)/1024=26 --> na #60 |
| auditd | Eventos de sistema | GPL-2.0+ | Fonte do `audit.log`, lido pelo BETA Agente ou pelo Wazuh |
| osquery | Inventário e conferência | Apache-2.0/GPL-2.0 | Cerca de 20 MB. Osquery e Wazuh somam cerca de 46 MB (referência da #60; a Comum até a T3 tem osquery e BETA Agente) <!-- evidencia: lab/resultados/rodada-1/agentes.jsonl media([*].osquery_pss_kib)/1024+media([*].wazuh_pss_kib)/1024=46~1 --> |
| LUKS (cryptsetup) | Cifra de disco | GPL-2.0+ | Base do controle em máquina sem Secure Boot |
| Secure Boot (shim/MOK ou cadeia própria) | Integridade de boot | Conforme o fornecedor | Cadeia própria só nas máquinas vendidas pela Beta |
| Conftest | Rejeitar exceção sem validade na CI | Apache-2.0 | Regra Rego |

Fora: ferramentas de EDR proprietárias, DLP que leia conteúdo ou tela, `sudo` local para usuário comum, loja de aplicativos com backend fechado (snap).

## 3. Contratos

- **Exceção:** `id`, `responsavel`, `motivo`, `tipo` (usb, software, dns, execucao), `alvo`, `grupo`, `ate` (data obrigatória). O esquema e a CI pertencem a `gestao/configuracao-como-codigo`. Este plano exige apenas o campo `ate` e o evento.
- **Evento de trava:** `tipo_trava`, `maquina`, `usuario_pseudonimo`, `acao`, `resultado`, `horario`. Sem URL, sem conteúdo, sem tela. Coletor e retenção em `gestao/inventario-auditoria-lgpd` e `seguranca/deteccao-e-resposta`.
- **Lista priorizada de travas:** tabela com `trava`, `ameaça coberta`, `custo de usabilidade`, `exceção típica`, `evento gerado`.
- **Regras de DNS:** categorias e modo auditoria são de `servidores/dns-e-filtragem`. Aqui só a saída do firewall e o DoH.
- **Perfil Escolar:** o manifesto traz `edicao: escolar`, que liga o filtro mais restrito (contrato de `estacao/instalador-e-provisionamento`).

## 4. Decisões

ADRs referenciadas: `docs/adr/estacao/nenhuma-instalacao-sem-ti.md`, `docs/adr/estacao/imutavel-preferido.md` (Aceito (delegado): imutável preferido, com travas por `noexec` e `fapolicyd` em qualquer base), `docs/adr/estacao/edicoes-lite-comum-escolar.md`, `docs/adr/gestao/tudo-como-codigo.md`, `docs/adr/produto/custo-zero-de-licenca.md`.

Escolhas locais:
1. **Prevenir primeiro, detectar depois.** Cada trava gera evento. Trava sem evento não conta.
2. **`noexec` e `fapolicyd` juntas.** O `noexec` barra o caso comum com custo baixo, e a allowlist fecha o resto. A decisão do dono sobre as duas camadas está em aberto, e o laboratório mede o custo.
3. **DNS é barreira leve.** Só visibilidade e bloqueio de uso casual. A trava real de VPN própria é impedir instalação e elevação.
4. **Auditoria antes do bloqueio em DNS.** O modo auditoria de 30 dias é de `servidores/dns-e-filtragem`.
5. **Exceção sempre com prazo.** Laboratório de arte, professor e TI recebem exceção, e a data vence sozinha.
6. **Privacidade como requisito.** Detectar shadow TI não autoriza vigiar o servidor público.
7. **Equipe mínima.** A IA mantém as regras e a bateria de contornos. Uma pessoa aprova exceções fora do padrão e lê o alerta enquanto `seguranca/deteccao-e-resposta` não estiver em operação.

### Achados do protótipo de token (16/12)
- Um módulo PKCS#11 instalado em `/usr` ou `/opt` já carrega pela regra `20-beta-sistema` do fapolicyd. Um módulo em tmpfs `noexec` não carrega.
- Para o `confiar-modulo.sh` ter efeito, o fapolicyd provavelmente precisa de `trust = debdb,file`. Isso não foi testado com o daemon ativo.
- A regra USBGuard `estacao/politicas/certificados/token/usbguard/50-token.conf` precisa entrar na ordem das regras de USB.

## 5. Riscos e mitigação

| Risco | Efeito | Mitigação |
|---|---|---|
| `noexec` quebra Wine, Python ou Electron | Trabalho interrompido | Medir. Prefixo Wine em caminho com exceção por prazo. Registrar solução por caso |
| `fapolicyd` no Debian sem backend dpkg maduro | Allowlist não confiável | Validar em laboratório. Alternativa: SELinux ou AppArmor |
| Flatpak de usuário passa pelo polkit | Software fora da lista | Fechar com `noexec` e allowlist |
| Bloqueio direto de categorias de DNS quebra trabalho | Chamado, resistência | Auditar 30 dias antes de bloquear |
| Evento sem destinatário | Trava cega | Dono do alerta definido em `seguranca/deteccao-e-resposta` |
| Máquina antiga sem Secure Boot | Boot por pendrive | LUKS, senha de firmware e imagem gerenciada |
| Exceção vira permanente | Deriva | `ate` obrigatório, CI rejeita |
| Coleta excessiva | Risco LGPD | Evento só de segurança, revisão de `gestao/inventario-auditoria-lgpd` |
| Dois inventários divergentes | Auditoria falha | Fonte única de software aprovado |

## 6. Estratégia de teste

- **Bateria de contornos (CA2):** Flatpak de usuário, AppImage, binário em `/home` e `/tmp`, script, `pip`, `npm`, troca de resolvedor, boot por pendrive, USB não aprovado, `sudo`. Para cada um: bloqueou? gerou evento? Rodada em cada finalista de `estacao/base-e-build` e na imagem final.
- **Efeito do `noexec`:** instalar e executar Wine, ambiente Python e app Electron com `noexec` ligado, registrar as quebras.
- **DNS e navegador:** DoH no Chromium, DoT em 853 e VPN por nome.
- **Eventos:** o coletor de teste (neutro: recebe do BETA Agente na Comum e do Wazuh onde houver) confere tipo, máquina e horário.
- **Exceções:** CI com exceção sem `ate` e com `ate` vencida.
- **Privacidade:** amostragem de eventos sem URL, conteúdo ou tela.
- **Boot:** pendrive não assinado em máquina com Secure Boot e em máquina antiga com senha de firmware.
- **Usabilidade:** a coluna "custo de usabilidade" é confirmada com a TI na primeira onda da homologação Alpha de `estacao/base-e-build`.
