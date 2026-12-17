# Plano — estacao/politicas-da-estacao

## 1. Arquitetura

```
repositório do tenant (gestao/configuracao-como-codigo): política como campo do esquema, calculada por camada
   |
   v
pacote de configuração calculado (um por máquina) + hash
   |
   v
agente de pull na estação (gestao/beta-control-uem e gestao/configuracao-como-codigo)
   |
   v
renderizadores por mecanismo nativo:
   dconf / kconfig / xfconf   polkit   sudoers   USBGuard   nftables   CUPS   autofs / pam_mount   systemd   store de certificados
   |
   v
relatório: hash aplicado + itens alterados + estado (osquery, samba-gpupdate --rsop)
```

Em órgão com AD, `samba-gpupdate` pode rodar como backend adicional, e o agente de pull continua mandando nas travas do núcleo.

## 2. Componentes escolhidos e licenças

| Componente | Papel | Licença | Observação |
|---|---|---|---|
| dconf (locks) | Travar chaves de interface em GNOME/Xfce | LGPL-2.1+ | `locks/` em `/etc/dconf/db/<perfil>.d/` |
| kconfig e KDE Kiosk | Travar interface do Plasma | LGPL/GPL | Chave com `[$i]`. Confirmar sintaxe na versão adotada |
| Xfce (xfconf, kiosk) | Travar interface do Xfce | GPL | Mecanismo de bloqueio a validar |
| polkit | Elevação pontual por ação | LGPL-2.1+ | Regras em `/etc/polkit-1/rules.d/` |
| sudoers | Privilégio local mínimo | ISC/BSD | Sem `sudo` local por padrão (`estacao/travas-shadow-ti`) |
| USBGuard | USB | GPL-2.0+ | A primeira regra que casa decide, padrão bloquear |
| nftables ou firewalld | Firewall | GPL-2.0 | Arquivo declarativo |
| CUPS | Impressoras | Apache-2.0 | `lpadmin`, filas, IPP |
| autofs ou `pam_mount` com Kerberos/SSSD | Pastas de rede | GPL/LGPL | A escolher |
| `samba-gpupdate` (Samba) | Backend GPO opcional em AD | GPL-3.0 | Senha, Kerberos, `smb.conf`, scripts, sudo. Disponível em qualquer base com Samba |
| SSSD | Identidade e acesso | GPL-3.0 | Controle de acesso por GPO opcional |
| Ansible `pull` ou agente do `gestao/beta-control-uem` | Entrega | GPL-3.0 | O escolhido é decisão de `gestao/configuracao-como-codigo` |
| Molecule e Testinfra | Teste por papel | MIT/Apache-2.0 | VM efêmera |
| osquery | Conferência do aplicado | Apache-2.0/GPL-2.0 | Cerca de 20 MB de PSS <!-- evidencia: lab/resultados/rodada-1/agentes.jsonl media([*].osquery_pss_kib)/1024=20 --> na #60 |

Fora: ADsys, Ubuntu Pro, Puppet e Salt (outro ecossistema para manter, sem ganho medido), FreeIPA como serviço, conversores ADMX.

## 3. Contratos

- **Esquema da política, camadas e classes de reação:** definidos por `gestao/configuracao-como-codigo`. Este plano consome os campos `mecanismo`, `valor`, `travado` e `reacao` (`impedir`, `reverter`, `alertar`) e não os redefine.
- **Tabela de equivalência (guia "do GPO ao Linux"):** arquivo de documentação mantido neste domínio, cada linha com `categoria`, `mecanismo`, `arquivo`, `como_travar`, `como_auditar`.
- **Relatório da estação:** `hash_pacote`, lista de itens aplicados, itens alterados localmente e classe de reação executada. O formato de auditoria final é de `gestao/inventario-auditoria-lgpd`.
- **Regras de USB, execução e DoH:** conteúdo é de `estacao/travas-shadow-ti` e `estacao/navegador-gerenciado`. Este plano só diz como são entregues.

## 4. Decisões

ADRs referenciadas: `docs/adr/gestao/tudo-como-codigo.md` (política como código, camadas), `docs/adr/identidade/identidade-multiprovedor-keycloak.md` (GPO só onde há AD), `docs/adr/produto/custo-zero-de-licenca.md`, `docs/adr/produto/desenvolver-o-minimo.md`, `docs/adr/estacao/nenhuma-instalacao-sem-ti.md`.

Escolhas locais (sujeitas à confirmação do dono nas perguntas em aberto):
1. **Mecanismos nativos em vez de agente próprio.** A Beta só escreve os arquivos e testa. O trabalho novo é o renderizador por mecanismo e a tabela de equivalência.
2. **GPO como backend opcional.** `samba-gpupdate` só entra a pedido do órgão com AD, dentro das travas do núcleo. O custo é manter dois caminhos, por isso é opcional.
3. **ADsys fora.** Só Ubuntu. Metade dos recursos exige Ubuntu Pro. Contraria o custo zero de licença.
4. **Impedir antes de reverter.** O usuário não vê a configuração mudar sozinha, e a trava vale na hora.
5. **Um desktop de cada vez.** A abstração entre dconf, kconfig e xfconf só nasce com o segundo exemplo real, para não criar abstração errada.
6. **Ordem de aplicação:** certificados do sistema antes do navegador, porque a AC raiz precisa existir antes de o navegador abrir.

## 5. Riscos e mitigação

| Risco | Efeito | Mitigação |
|---|---|---|
| Perfil dconf por grupo sem mecanismo no login | Política por usuário não vale | Validar em PoC (script no PAM ou perfil por máquina) |
| Usuário muda configuração e a trava não existe naquele mecanismo | Deriva | Classe `alertar` mais osquery |
| Dois caminhos de política (Git e GPO) | Conflito | Núcleo vence; precedência por camada; teste de conflito |
| Linhas "não verificadas" do `samba-gpupdate` para navegador, firewall e impressora | Cobertura menor que a esperada | Testar antes de prometer |
| `reverter` fecha trabalho do usuário | Perda de dados | Classe por perfil; saúde nunca fecha sessão |
| Reaplicação de política quebra tela travada em máquina compartilhada | Chamado | Reaplicar no logout e no boot, com janela definida em `estacao/base-e-build` |
| Equipe pequena para manter mecanismo por desktop | Atraso | Começar por um desktop e usar a IA para os testes de cada papel |

## 6. Estratégia de teste

- **Por papel:** Molecule e Testinfra em VM efêmera com sessão gráfica. Exemplos: a chave de papel de parede está travada, a regra USBGuard bloqueia a classe 08 para o grupo X, a regra polkit só permite a ação de rede ao grupo definido.
- **Usuário comum:** automação tenta desfazer cada política pela interface e deve falhar.
- **Reação:** pelo menos três itens por classe (`impedir`, `reverter`, `alertar`).
- **Backends:** órgão de teste com AD (`samba-gpupdate`), máquina sem AD (agente de pull), nas bases finalistas.
- **Reversão:** voltar um pacote e comparar o estado.
- **Piloto:** primeira onda da homologação Alpha de `estacao/base-e-build`, com revisão de um administrador vindo de AD.
