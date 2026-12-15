# Equipe mínima: uma IA, uma ou duas pessoas e a comunidade

- **Domínio:** produto
- **Data:** 2026-12-15
- **Status:** Aceito
- **Fontes:** issues #50, #54, #13 (fundacaobeta/distro-estacao-beta)

## Contexto
O dono informou que a equipe dedicada ao produto será **uma IA, mais uma ou duas pessoas e a comunidade** (resposta às perguntas 9 e 13). As estimativas anteriores (#50) previam de 3 a 5 pessoas para uma derivada fina de Debian, e mais de 15 para um hard fork.

## Decisão
Todo o desenho parte desta restrição. As escolhas devem minimizar a manutenção contínua. O trabalho repetitivo (build, testes, triagem, documentação, relatórios) é feito por agente de IA em CI. As pessoas ficam com aprovação, laboratório físico, jurídico, compras e relação com prefeituras. As tarefas que exigem pessoa são marcadas `[humano]` nos `tasks.md`.

## Status
Aceito.

## Consequências
- Componentes com operação pesada (por exemplo, e-mail próprio, Kubernetes, SOC 24/7) só entram quando houver contrato que pague a operação (`produto/modelo-comercial-aberto-20-por-cento`).
- Imagem imutável gerada por CI passa a ser preferida (`estacao/imutavel-preferido`).
- Hard fork de distro inteira fica fora. Hard fork só de componente pequeno e com gatilho (`produto/desenvolver-o-minimo`).
- Dependência forte da comunidade e de upstream: a Beta precisa contribuir para que os projetos que usa continuem vivos (`produto/contribuicao-upstream-artcraft`).
