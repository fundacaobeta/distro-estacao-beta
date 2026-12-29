# Workstation: Mesa livre por padrão, driver proprietário da NVIDIA só por exceção

- **Domínio:** estacao
- **Data:** 2026-12-17
- **Status:** Aceito (delegado)
- **Fontes:** issue #21 (fundacaobeta/distro-estacao-beta); ADRs `produto/politica-de-licencas-osi-fsf` e `produto/custo-zero-de-licenca`; spec `estacao/edicoes-e-ambiente-grafico` (R5)

## Contexto
Os perfis `engenharia-cad`, `geoprocessamento` e `audiovisual` pedem GPU dedicada. O driver proprietário da NVIDIA é gratuito e redistribuível, mas não é software livre: o Debian o mantém fora de `main` (áreas `non-free` e `non-free-firmware`, conferido em sources.debian.org). Os módulos de kernel abertos da NVIDIA (`open-gpu-kernel-modules`, MIT e GPL-2.0, conferido no arquivo COPYING do repositório) vêm com biblioteca de usuário e firmware GSP fechados. O Mesa (nouveau, com NVK para Vulkan, e os drivers de AMD e Intel) é MIT (docs.mesa3d.org/license). A ADR `produto/politica-de-licencas-osi-fsf` (Proposto) exige OSI ou FSF só de componente crítico: identidade, gestão, atualização, segurança e escritório. Driver de vídeo não está nessa lista. O custo zero não é violado, pois o driver não tem taxa. O que muda é a manutenção: módulo de kernel fora da árvore, atualização atrelada ao kernel e `Secure Boot` com chave própria.

## Decisão
1. **Padrão:** a imagem da Workstation traz só Mesa. Nenhum pacote do driver proprietário entra na imagem, e o verificador da imagem reprova se algum aparecer.
2. **Exceção por perfil:** o driver proprietário é instalado pela TI, nunca pelo usuário, quando houver **medição** de que Mesa não atende (por exemplo, renderização Blender com CUDA ou OptiX, ou aceleração de vídeo em Kdenlive). A exceção vale para um perfil, tem responsável, motivo, versão e sha256 do pacote e data de revisão, no mesmo formato das demais exceções do tenant.
3. **Origem e ciclo:** o pacote vem do repositório `non-free` da base, nunca de instalador `.run` do fabricante. A exceção é revista quando o kernel ou o ramo do driver mudar.
4. **Firmware** de GPU (AMD, Intel, NVIDIA GSP) não é driver e segue a regra geral de firmware redistribuível da base, listado no SBOM.

## Status
Aceito (delegado), em 2026-12-28, por delegação expressa do dono de 17/12/2026, revisável por ele a qualquer momento. A exceção à linha "só livre" vale só para um componente que não está na lista de críticos da ADR de licenças, com Mesa por padrão e medição antes de qualquer exceção.

## Consequências
- Aceita a exceção por perfil, com medição. Sem ela, os perfis de CAD e audiovisual com GPU NVIDIA ficam em nouveau e NVK, que não têm CUDA e podem ser mais lentos. Isso não foi medido nesta rodada.
- GPU legada (Maxwell, Pascal, Volta) segue a regra R5 de `estacao/edicoes-e-ambiente-grafico`, que já cita o ramo 580. Esta ADR só a enquadra como exceção registrada.
- No Fedora e no AlmaLinux, o driver não está nos repositórios oficiais. Ele exige um repositório de terceiros, que a política de supply chain (digests fixados) não aceita sem decisão própria.
- `Secure Boot` com módulo fora da árvore pede cadastro de chave (MOK) na máquina. Isso é passo de pessoa `[humano]`.
- Se a ADR de licenças virar regra para todos os componentes, esta exceção precisa de revisão.
