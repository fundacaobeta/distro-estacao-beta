# Estado da arte: instalador e construção de mídia

Acesso às fontes em 21/12/2026. Escopo: o motor de instalação e as ferramentas que geram ISO e imagem de disco. Base: `docs/specs/estacao/instalador-e-provisionamento/spec.md` (pergunta em aberto: "Calamares, instalador nativo da base com perfil gerado, ou interface fina sobre `bootc install`") e `estacao/instalador/ESTUDO.md`, que já traz um estudo detalhado.

## Resultado em poucas linhas
- **Bem escolhido:** o desenho do `ESTUDO.md` (chamar `bootc install` no `motor/instalar.sh` e gerar o kickstart ou o preseed a partir do manifesto) integra o que já existe, conforme `produto/desenvolver-o-minimo`. Nenhuma ferramenta nova encontrada muda isso.
- **Merece revisão:** o `ESTUDO.md` e as imagens de teste usam o bootc 1.17.1 num contêiner Fedora 43. O bootc está em 1.17.7. O Fedora 43 já saiu de suporte (as imagens passaram para a 45 em 22/12/2026, o estudo continua datado da 43) (ver `base-imutavel.md`).
- **Desatualizado (aviso):** o `bootc-image-builder` virou só configuração de imagem de contêiner. Os fontes agora estão em `osbuild/image-builder`, e o `osbuild/image-builder-cli` foi arquivado. Quem chama `bootc-image-builder` em script deve acompanhar a mudança de nome. Não há ADR a propor, porque o repositório não fixa a ferramenta por digest nem por nome de repositório (busca por `centos-bootc`, `osbuild/` e `image-builder-cli` em `estacao/`, `docs/`, `.github/`, `ci/` e Makefile: nenhuma ocorrência).
- O Calamares só serve como plano B, e seu repositório mudou de forja.

## Ferramentas

| Ferramenta | Versão atual | Saúde e licença | Fonte (acesso 21/12/2026) |
|---|---|---|---|
| bootc | 1.17.7 (21/12/2026) | ativo, bot de release, mudança de campos do journal na 1.17.7 | https://github.com/bootc-dev/bootc/releases/tag/v1.17.7 |
| bootc-image-builder | imagem `quay.io/centos-bootc/bootc-image-builder` ainda publicada; fontes migradas para `osbuild/image-builder` (v93.0.0, 15/12/2026) | repositório de configuração ativo (push 21/12/2026), Apache-2.0 | https://github.com/osbuild/bootc-image-builder, https://github.com/osbuild/image-builder |
| osbuild | v199 (16/12/2026) | ativo, releases quase semanais, Apache-2.0 | https://github.com/osbuild/osbuild/releases |
| image-builder-cli | v69 (17/06/2026) | **arquivado** em 01/09/2026, fundido em `image-builder` | https://github.com/osbuild/image-builder-cli |
| Anaconda | anaconda-46.12 (16/12/2026) | ativo, GPL-2.0 | https://github.com/rhinstaller/anaconda/releases |
| Calamares | v3.4.3 (10/09/2026) no Codeberg | desenvolvimento migrou do GitHub (arquivado em 06/05/2025, última versão lá 3.3.14) para o Codeberg; ritmo de cerca de 2 versões por ano; licença do repositório GitHub não identificada pela API (o `ESTUDO.md` registra GPL-3.0-or-later) | https://codeberg.org/Calamares/calamares, https://github.com/calamares/calamares |

## Leitura por opção

### bootc install (`to-disk` e `to-filesystem`)
- É o instalador oficial para as bases Fedora e Alma. O `ESTUDO.md` já executou `to-disk --via-loopback` com sucesso em contêiner. Zero código novo além do motor da Beta.
- Ponto de atenção: a 1.17.7 mudou os campos do journal ("pode quebrar quem dependia dos campos anteriores", nota de versão). Se o motor lê o journal do bootc, repetir o teste com 1.17.7. **Não verificado.**
- Também há trabalho em andamento com composefs e LUKS no systemd-repart (notas da 1.17.7). É sinal de que a criptografia de disco com bootc está amadurecendo, relevante para a classe de dados sensíveis dos perfis. Não testado.

### Anaconda com kickstart
- Ativo e mantido pelo Fedora e pela Red Hat. Reaproveita interface e PXE. O kickstart tem `ostreecontainer` e o comando `bootc` (Fedora 43 em diante), segundo o `ESTUDO.md`.
- É a via com menos código para quem quer tela pronta. Fica como segunda via, depois do `bootc install` puro.

### Calamares
- Maduro, mas com mantenedor pequeno e migração de forja em 2025. O repositório do GitHub está arquivado desde 06/05/2025, e o projeto continua no Codeberg. Quem for usar deve apontar para o Codeberg e conferir a assinatura dos lançamentos.
- A Calamares não tem suporte nativo a imagem OCI de bootc. Usá-lo exigiria um módulo próprio. Isso contraria `produto/desenvolver-o-minimo`. Mantém-se como plano B para o Debian, só se o preseed não bastar (como já está no `ESTUDO.md`).

### debian-installer (preseed)
- Motor nativo do Debian 13. Sem dado novo nesta rodada: a versão do instalador acompanha o Debian 13.8 (21/11/2026). Não consultado em separado.

### osbuild e bootc-image-builder
- Geram ISO, imagem de disco (qcow2, raw) e ISO com kickstart embutido a partir da imagem OCI. É a forma de produzir a "mídia única" da spec (R11) sem escrever gerador próprio.
- Atenção à migração de repositórios (acima). Prefira fixar a imagem do construtor por digest, como o repositório já faz com as bases, e registrar em `.github/DIGESTS-PROPOSTOS.md`.

## O que integrar em vez de desenvolver
- Mídia ISO e imagem de disco: `bootc-image-builder` (imagem publicada) ou osbuild direto. Evita escrever montador de ISO.
- Tela de instalação: Anaconda (kickstart gerado) em vez de nova interface. A pergunta de uso pode virar um `%pre` que lê o manifesto, conforme o `ESTUDO.md`.
- PXE ou UEFI HTTP boot (R11): suporte nativo do Anaconda. Como se automatiza a WebUI do Anaconda para o fluxo "TI escolhe o perfil": não verificado.

## Não confirmado
- CVEs de bootc, Anaconda, osbuild e Calamares nesta rodada: não consultados.
- Se a imagem `bootc-image-builder` atual gera ISO para Debian: não verificado. Ela é voltada a imagens bootc (Fedora, CentOS, Alma).
- Licença atual do Calamares no Codeberg: lida só no `ESTUDO.md`, não revalidada.
