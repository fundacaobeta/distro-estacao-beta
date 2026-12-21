# Módulo opcional `vscodium`

VSCodium (MIT) como camada opcional sobre a imagem Workstation. Decisão do dono de 18/12/2026: os desenvolvedores usam o Orca e não o VS Code, mas algumas máquinas precisam do VSCodium. ADR: `estacao/vscodium-modulo-opcional`. O editor padrão da Workstation é o Kate.

## Como a TI liga o módulo

1. **Decisão (manifesto do instalador).** Por máquina: `modulos_extra` na pergunta ou no pré-cadastro (`vscodium` na coluna `modulos_extra`). Por tenant: o repositório do tenant lista o módulo nas máquinas ou secretarias que o recebem. Nenhum perfil o traz por padrão, nem `desenvolvimento`; o catálogo o marca `opcional: true` e os validadores recusam um perfil que o liste.
2. **Imagem (camada própria).** O módulo não é instalado em máquina em uso (`estacao/nenhuma-instalacao-sem-ti`).
   - **Imagem imutável (bootc: Fedora, Alma).** O Containerfile do tenant parte da imagem Workstation e acrescenta a camada `Containerfile.vscodium`. A TI constrói e publica essa imagem para as máquinas com o módulo, e as demais seguem na Workstation pura. Em bootc, termine a camada com `RUN bootc container lint`.
   - **Debian (insumo do pendrive, não bootc).** A mesma camada serve de insumo para a imagem do pendrive daquelas máquinas.

```
# a partir de estacao/imagens/
docker build --build-arg BASE_WORKSTATION=<imagem-workstation> \
  -f workstation/modulos/vscodium/Containerfile.vscodium -t <imagem-workstation-vscodium> .
```

## O que o `instalar-vscodium.sh` faz

- Baixa o `.deb` (Debian) ou `.rpm` (Fedora, Alma) do release oficial `VSCodium/vscodium`, versão `1.143.17232`, e **confere o sha256 fixado por arquitetura** (arm64, amd64, aarch64, x86_64). Os quatro hashes são o campo `digest` dos assets do release.
- Não usa repositório de terceiros (sem `sources.list`, `yum.repos.d` nem chave GPG).
- Remove `extensionsGallery` (Open VSX) do `product.json`: sem marketplace. Extensões só pelo catálogo da TI (T9 da spec, pendente).
- Garante o `chrome-sandbox` com setuid (`chmod 4755` e conferência), como o Chromium, enquanto os namespaces de usuário estão fechados (R5).
- Grava `/etc/estacao-beta/modulos/vscodium`. O `verificar-workstation` passa a exigir `codium-binario`, `codium-chrome-sandbox-setuid` e `codium-sem-marketplace`; sem a marca e sem o binário, ele só informa `modulo-vscodium-ausente`.

`sh instalar-vscodium.sh --mostrar` imprime formato, URL e sha256 da máquina atual, sem rede e sem instalar. Para atualizar a versão, troque `CODIUM_VERSAO` e os quatro hashes no mesmo PR.

## Testes

`sh estacao/imagens/testar.sh` (estático, sem rede): sintaxe do script, 4 hashes de 64 hex, conferência `sha256sum -c`, remoção de `extensionsGallery`, `chmod 4755` e conferência do setuid, ausência de repositório de terceiros, tabela de URLs por arquitetura via `--mostrar`, recusa de arquitetura sem pacote, e que nenhuma `Containerfile.workstation` cita o VSCodium. A prova de build está em `../ESTUDO.md` (seção de 20/12/2026).
