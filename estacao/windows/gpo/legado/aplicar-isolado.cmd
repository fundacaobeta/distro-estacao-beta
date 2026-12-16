@echo off
rem Estacao Beta - endurecimento do nivel ISOLADO (Windows 7 e XP). Idempotente.
rem Uso: aplicar-isolado.cmd <win7^|xp> <AAAA-MM-DD> <JUSTIFICATIVA_ID> [/srp]
rem   win7 ou xp        versao do sistema
rem   AAAA-MM-DD        data de saida prevista da maquina
rem   JUSTIFICATIVA_ID  registro de justificativa no repositorio do tenant
rem   /srp              tambem importa srp-win7-xp.reg (sem modo auditoria; teste em VM antes)
rem Variavel opcional BETA_ADMIN_IP: unico IP que pode chegar na porta 445 (no XP e a
rem unica protecao possivel contra SMBv1). Sem ela, a entrada fica toda bloqueada.
rem Este arquivo e os .reg ficam em C:\EstacaoBeta\legado (copiados da midia por $OEM$).
setlocal
set NIVEL=%~1
set SAIDA=%~2
set JUST=%~3
set AQUI=%~dp0

if "%NIVEL%"=="" goto uso
if "%SAIDA%"=="" goto uso
if "%JUST%"=="" goto uso
if /i not "%NIVEL%"=="win7" if /i not "%NIVEL%"=="xp" goto uso

reg import "%AQUI%isolado-comum.reg" || goto erro

rem Registro de justificativa e data de saida (lido pelo inventario)
reg add "HKLM\SOFTWARE\EstacaoBeta\Isolado" /v Nivel /t REG_SZ /d "%NIVEL%" /f >nul || goto erro
reg add "HKLM\SOFTWARE\EstacaoBeta\Isolado" /v DataSaida /t REG_SZ /d "%SAIDA%" /f >nul || goto erro
reg add "HKLM\SOFTWARE\EstacaoBeta\Isolado" /v JustificativaId /t REG_SZ /d "%JUST%" /f >nul || goto erro

if /i "%NIVEL%"=="win7" goto win7
goto xp

:win7
reg import "%AQUI%isolado-win7.reg" || goto erro
sc config lanmanworkstation depend= bowser/mrxsmb20/nsi >nul
sc config mrxsmb10 start= disabled >nul
netsh advfirewall set allprofiles state on >nul
netsh advfirewall set allprofiles firewallpolicy blockinbound,allowoutbound >nul
if defined BETA_ADMIN_IP netsh advfirewall firewall add rule name="Beta-SMB-admin" dir=in action=allow protocol=TCP localport=445 remoteip=%BETA_ADMIN_IP% >nul
goto srp

:xp
rem O XP so fala SMBv1: nao da para desligar. Protecao: firewall (SP2 ou mais novo) sem excecoes.
netsh firewall set opmode mode=ENABLE exceptions=DISABLE >nul
if defined BETA_ADMIN_IP netsh firewall add portopening protocol=TCP port=445 name=Beta-SMB-admin mode=ENABLE scope=CUSTOM addresses=%BETA_ADMIN_IP% >nul
goto srp

:srp
if /i "%~4"=="/srp" reg import "%AQUI%srp-win7-xp.reg" || goto erro
echo Endurecimento isolado aplicado (%NIVEL%). Reinicie a maquina.
exit /b 0

:uso
echo Uso: aplicar-isolado.cmd ^<win7^|xp^> ^<AAAA-MM-DD^> ^<JUSTIFICATIVA_ID^> [/srp]
exit /b 2

:erro
echo ERRO ao aplicar o endurecimento isolado.
exit /b 1
