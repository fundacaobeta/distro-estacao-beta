# Spec identidade/identidade-na-estacao — Login da máquina e identidade no desktop

## 1. Contexto

A estação precisa autenticar o servidor público contra o diretório do órgão: ingresso no domínio, Kerberos, SSSD, cache para login offline, grupos que viram papéis, home do usuário e MFA (#4). O dono decidiu que o AD é só uma das formas de identidade e que o login da máquina é um problema diferente do login de aplicação (#16, ADR `identidade/identidade-multiprovedor-keycloak`). O servidor de identidade (diretório e Keycloak) e o contrato de identidade pertencem a `identidade/servidor-de-identidade`. Esta spec trata só do lado cliente, e a parametrização por órgão vem do `tenant.yaml` e do DNS SRV, sem rebuild da imagem (#4, #18).

## 2. Objetivo

Um servidor público liga a estação, entra com a credencial do órgão (com ou sem rede), recebe os papéis certos e acessa seus arquivos, sem que o órgão precise de ajustes manuais na máquina. Tudo vem de configuração versionada.

## 3. Requisitos

- **R1.** A estação ingressa no diretório do tenant (UCS como padrão, Samba AD como alternativa, AD Microsoft, FreeIPA ou OpenLDAP) de forma automatizada no primeiro boot. O ingresso usa credencial descartável ou delegada, nunca a senha de um administrador.
- **R2.** A imagem traz SSSD, Kerberos e os módulos necessários. O provedor e os parâmetros do órgão vêm do pacote de configuração do tenant (bloco `identidade`, contrato em `identidade/servidor-de-identidade`) e do DNS SRV, sem rebuild.
- **R3.** O login funciona com o servidor ou a rede fora do ar, usando o cache do SSSD, por no máximo `identidade.cache_offline_dias` (padrão proposto de 30 dias, parâmetro por tenant).
- **R4.** Ao voltar a rede, uma conta desativada ou revogada no diretório perde o acesso no primeiro contato com o servidor. Fica documentado o intervalo em que a conta revogada ainda entra offline.
- **R5.** Os grupos do contrato (`beta-*` e `sec-*`) chegam à estação pelo SSSD e controlam: `sudo` local (só `beta-ti` e `beta-suporte`), perfil de desktop e de navegador por secretaria, e permissões definidas por `estacao/politicas-da-estacao`.
- **R6.** Usuário local de administração não existe por padrão. Existe uma conta de emergência por máquina com senha única gerada no ingresso, guardada no cofre do tenant (classe B de segredos, `gestao/configuracao-como-codigo`).
- **R7.** O diretório pessoal do usuário é criado no primeiro login (local por padrão). O acesso a compartilhamentos SMB usa Kerberos, sem pedir senha de novo.
- **R8.** O MFA da estação segue o provedor: OTP do FreeIPA, token/cartão ICP-Brasil via PKCS#11 (referência a `aplicativos/certificados-e-assinatura`), ou nenhum no 1.0 para AD sem segunda camada. O MFA de aplicações web fica no Keycloak.
- **R9.** O login da estação com **Entra ID e Google Workspace é suportado** (decisão do dono) e passa pelo Keycloak, pelo mecanismo escolhido em `identidade/servidor-de-identidade` (plano, seção 3.9). A imagem traz o cliente necessário e o `tenant.yaml` o ativa por `identidade.maquina.login_nuvem`. Himmelblau e Secure LDAP são perfis opcionais de apoio, desligados por padrão.
- **R10.** O SSSD respeita o orçamento de memória das edições de 2 GB e de 4 GB, e seu consumo é medido e registrado (ele é serviço do sistema, não um agente de gestão).
- **R11.** O teste de ingresso, login, offline, revogação e grupos roda no pipeline, em VM efêmera, contra o servidor de domínio de teste (UCS ou, se reprovado na PoC, Samba AD).

## 4. Critérios de aceite

- **CA1 (R1, R2).** Uma VM nova, com o pacote de um tenant de teste, ingressa sozinha no servidor de domínio de teste (UCS e Samba AD) em até 5 minutos após o primeiro boot (tempo a medir) e `id usuario@dominio` devolve os grupos esperados. Nenhum segredo de administrador existe na imagem nem no pacote.
- **CA2 (R1).** O mesmo roteiro funciona contra FreeIPA com OTP e contra AD Microsoft de teste, e o resultado entra na matriz de `identidade/servidor-de-identidade`.
- **CA3 (R3).** Com o servidor de identidade fora do ar, um usuário que já entrou antes faz login e abre a sessão. Um usuário que nunca entrou na máquina é recusado com mensagem clara em português.
- **CA4 (R3, R4).** O cache expira após `cache_offline_dias` (teste com valor de 1 dia e relógio avançado). Uma conta desativada no diretório não consegue novo login assim que a estação alcança o servidor.
- **CA5 (R5).** Um usuário de `beta-ti` executa `sudo`, e um de `beta-servidor` não. O perfil de navegador da secretaria muda quando o usuário muda de grupo, sem alterar a imagem.
- **CA6 (R6).** A conta de emergência existe, a senha é diferente em cada máquina, e a leitura da senha exige acesso ao cofre (teste com duas VMs).
- **CA7 (R7).** No primeiro login, o home é criado com permissão 0700, e um compartilhamento SMB de teste abre sem pedir senha.
- **CA8 (R8).** Login com OTP do FreeIPA exige o segundo fator. O caso ICP-Brasil só é aceito quando a spec `aplicativos/certificados-e-assinatura` entregar o leitor e a cadeia, e fica como "não testado" até lá.
- **CA9 (R9).** Com Entra e, depois, com Google, um usuário de teste entra na estação passando pelo Keycloak. Com a rede cortada o login continua pelo prazo do cache, e a conta revogada é recusada quando a estação alcança o servidor. Resultado "funciona" para os dois provedores. Qualquer ressalva vai ao dono, e o resultado entra na matriz de `identidade/servidor-de-identidade`.
- **CA10 (R10).** O PSS do `sssd` e dos filhos em repouso, medido em máquina de 2 GB, está registrado. O valor entra no orçamento da edição (`estacao/edicoes-e-ambiente-grafico`), e a meta é ficar abaixo de 30 MB no total (proposta, a validar).
- **CA11 (R11).** O pipeline falha quando se quebra o ingresso, o cache ou o mapeamento de grupos (mutação intencional de teste).

## 5. Fora de escopo

- O servidor de identidade, o Keycloak e o contrato de identidade (`identidade/servidor-de-identidade`).
- GPO do AD em Linux (ADsys exige Ubuntu Pro, que está fora por custo zero). As políticas vêm do pacote do tenant (`estacao/politicas-da-estacao`).
- Login gráfico por OIDC direto (experimental no upstream).
- Roaming de perfil e sincronização de home entre máquinas.
- Leitor e cadeia ICP-Brasil (`aplicativos/certificados-e-assinatura`).
- Impressoras e VPN/Wi-Fi corporativo 802.1X.

## 6. Dependências

- Specs: `identidade/servidor-de-identidade` (dona do contrato), `estacao/instalador-e-provisionamento` (primeiro boot e perfil de uso), `estacao/politicas-da-estacao`, `estacao/base-e-build` (pacotes na imagem), `estacao/edicoes-e-ambiente-grafico` (orçamento de RAM), `gestao/configuracao-como-codigo` (pacote e segredos), `servidores/dns-e-filtragem` (SRV), `aplicativos/certificados-e-assinatura`.
- ADRs: `identidade/identidade-multiprovedor-keycloak`, `estacao/imutavel-preferido`, `estacao/nenhuma-instalacao-sem-ti`, `produto/custo-zero-de-licenca`, `produto/equipe-ia-e-comunidade`.

## 7. Perguntas em aberto

1. **Cache offline:** quantos dias e o que acontece se o provedor for revogado durante o tempo offline (#16, pergunta 5). O padrão de 30 dias é uma proposta.
2. **MFA no login da máquina:** de onde vem o segundo fator no Entra, no Google e no AD (#16, pergunta 4; #4).
3. **Home:** local, roaming ou compartilhamento por padrão em escola e saúde (#4). Adotado: local.
4. **Mecanismo técnico do login com Entra e Google via Keycloak:** a escolha sai da PoC de `identidade/servidor-de-identidade` (plano, seção 3.9). O nível de suporte já está decidido (suportado).
5. **Quem custodia** a conta de ingresso e a senha de emergência: órgão, consórcio ou Fundação (#4, #16 pergunta 7).
