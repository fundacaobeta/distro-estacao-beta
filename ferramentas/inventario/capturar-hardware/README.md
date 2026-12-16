# Capturar hardware (Windows)

Um comando que lê o hardware de um computador Windows e gera um arquivo que diz ao projeto Estação Beta se a máquina serve para os testes: boot por pendrive (x86-64, UEFI), máquina virtual com KVM, Secure Boot, RAM e vídeo. O arquivo também indica o desenho de pendrive a usar.

## O que ele faz

- Lê o hardware pelo próprio Windows (fabricante, BIOS, UEFI ou BIOS legado, Secure Boot, TPM, CPU, virtualização, RAM, discos, USB, vídeo, rede, bateria, versão do Windows, BitLocker).
- **Mostra na tela tudo o que vai ser salvo e só grava se você responder `S`.**
- Grava na área de trabalho a pasta `BetaHardware-<data>` (com `hardware.json` e `resumo.txt`) e o arquivo `BetaHardware-<data>.zip`.
- Não instala nada, não precisa de administrador e não envia nada pela rede.

## O que ele não coleta

Nome do computador, nome de usuário, conta Microsoft, endereço MAC, IP, nome de rede Wi-Fi, números de série, nomes ou seriais de dispositivos USB e lista de programas. O código `id_captura` é sorteado na hora e não vem de nada da máquina.

Sem administrador, TPM, Secure Boot e BitLocker podem sair incompletos. Isso fica registrado em `exige_admin` e a captura continua. Rodar como administrador é opcional e só completa esses itens.

## Como rodar

Abra o PowerShell (menu Iniciar, digite `PowerShell`), vá até a pasta que recebeu e cole:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\capturar-hardware.ps1
```

Para só ver, sem gravar nada, acrescente `-Revisar`. Outras formas (por URL, ou sem rodar script) estão em [COMANDO.md](COMANDO.md).

## O que enviar

Anexe o `BetaHardware-<data>.zip` na issue combinada ou envie pelo canal combinado com a equipe. Antes de enviar, abra `resumo.txt` e confira. O arquivo contém um bloco **RECOMENDACOES** com o que fazer antes do teste: desligar o Secure Boot, guardar a chave do BitLocker, mudar a ordem de boot.

**Atenção ao BitLocker:** se ele estiver ligado, mudar o Secure Boot ou a ordem de boot pode pedir a chave de recuperação ao abrir o Windows. Anote a chave antes de mexer no firmware.

## Como apagar depois

Mova para a Lixeira a pasta `BetaHardware-<data>` e o `.zip` da área de trabalho, e a cópia do script, se baixou uma. O script não deixa mais nada no computador (um arquivo temporário só existe na variante por URL, em `%TEMP%\capturar-hardware.ps1`).

## Para quem mantém

| Arquivo | Função |
|---|---|
| `capturar-hardware.ps1` | O script (Windows PowerShell 5.1 e PowerShell 7, só ASCII) |
| `capturar-hardware.ps1.sha256` | Hash publicado (regerar a cada mudança do script) |
| `COMANDO.md` | O comando de uma linha, variantes e versão sem script |
| `esquema/beta.hardware.v1.schema.json` | Esquema do `hardware.json` (campos não previstos são rejeitados) |
| `testar.sh` | Testes sem rede (`make test-ferramentas`); `BETA_COM_DOCKER=1` roda também o PowerShell 7 e o PSScriptAnalyzer no contêiner |
| `testes/` | Testes em PowerShell, validador, analisador e JSON de exemplo |
| `ESTUDO.md` | Fontes e decisões de desenho |

Limite: nenhuma seção específica de Windows foi executada em Windows real. Veja a lista `[humano]` em `testes/PENDENTE-EM-WINDOWS.md`.

Regerar o hash: `shasum -a 256 capturar-hardware.ps1 > capturar-hardware.ps1.sha256` e copiar o valor para o `COMANDO.md`.
