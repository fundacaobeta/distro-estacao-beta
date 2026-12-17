#!/usr/bin/env bash
# bancada-titulo: VMs Windows do kit (11, 10, 7 e XP): prepara respostas e comandos de VM, valida o kit no host e guia os passos manuais
# bancada-tempo: 20 min de preparo no host; 2-4 h por sistema com a pessoa nas VMs
# bancada-risco: leitura
# bancada-requer:
# bancada-comandos: python3
# bancada-pacotes-debian: qemu-system-x86 qemu-utils ovmf swtpm mtools dosfstools python3
# bancada-pacotes-fedora: qemu-kvm edk2-ovmf swtpm mtools dosfstools python3
# bancada-nota: nao instala nada e nao altera o sistema. Gera, FORA do repositorio (BETA_BANCADA_VM_DIR, padrao ~/beta-bancada-vm), os arquivos de resposta com senhas aleatorias de teste e os scripts qemu-*.sh, que a PESSOA executa. A midia do Windows e da prefeitura (ou ISO de avaliacao da Microsoft, termos a conferir) e nunca entra no repositorio. Sem rede nas VMs 7 e XP.
#
# Uso: lab/bancada-x86/modulos/10-windows.sh [--importar]
#   BETA_BANCADA_VM_DIR=DIR     onde ficam discos, respostas e scripts (padrao: ~/beta-bancada-vm)
#   --importar                  depois de rodar coletar.ps1 na VM, le os JSON dos discos de troca (troca-*.img), valida e consolida
set -u
AQUI=$(cd "$(dirname "$0")" && pwd)
. "$AQUI/../lib/bancada.sh"
b_inicio "10-windows" "$0"

IMPORTAR=0; [ "${1:-}" = --importar ] && IMPORTAR=1
WIN=$(b_repo estacao/windows); INV=$(b_repo ferramentas/inventario)
VM=${BETA_BANCADA_VM_DIR:-$HOME/beta-bancada-vm}
case "$VM" in "$BANCADA_RAIZ"|"$BANCADA_RAIZ"/*) b_teste vm-dir falha "O diretorio das VMs fica fora do repositorio" "fora do git" "$VM"; b_fim; exit $? ;; esac
mkdir -p "$VM"; chmod 700 "$VM"

# ---------------- A. verificacoes do kit no host (sem VM)
if python3 -m unittest discover -s "$WIN/tests" -p 'test_*.py' >"$B_DIR/unittest.log" 2>&1; then
  b_teste kit.unittest ok "estacao/windows/tests: $(grep -E '^Ran ' "$B_DIR/unittest.log" | head -1)"
else b_teste kit.unittest falha "estacao/windows/tests passam" "OK" "$(tail -n 3 "$B_DIR/unittest.log" | tr '\n' ' ')"; fi

# ---------------- B. respostas por sistema (senhas e blob de TESTE, geradas agora)
DATA_FUT=$(python3 -c 'import datetime;print((datetime.date.today()+datetime.timedelta(days=365)).isoformat())')
render() { # modelo saida nome-imagem
  python3 - "$WIN/respostas" "$1" "$2" "$3" "$DATA_FUT" <<'PY'
import os, secrets, sys
sys.path.insert(0, sys.argv[1])
import renderizar as r
modelo, saida, imagem, data = sys.argv[2], sys.argv[3], sys.argv[4], sys.argv[5]
texto = open(os.path.join(sys.argv[1], modelo), encoding="utf-8").read()
fixos = {"BLOB_INGRESSO": "TESTE-SEM-DOMINIO-A-juncao-ao-dominio-vai-falhar-de-proposito", "FUSO_HORARIO": "E. South America Standard Time",
         "NOME_COMPUTADOR": "BANCADA-" + modelo.split("-")[-1].split(".")[0].upper()[:6], "NOME_IMAGEM": imagem,
         "JUSTIFICATIVA_ID": "BANCADA-TESTE", "DATA_SAIDA": data, "BETA_ADMIN_IP": "10.0.2.2"}
v = {}
for n in r.variaveis_do_modelo(texto):
    v[n] = fixos.get(n) or ("Bt-" + secrets.token_hex(8) if "SENHA" in n else "bancada")
out = r.renderiza(texto, v, xml=modelo.endswith(".xml"))
open(saida, "w", encoding="utf-8", newline="").write(out)
os.chmod(saida, 0o600)
print(",".join(r.variaveis_do_modelo(texto)))
PY
}
mkdir -p "$VM/respostas"; chmod 700 "$VM/respostas"
declare -A MODELO=([win11]=autounattend-win11.xml [win10]=autounattend-win10.xml [win7]=unattend-win7.xml [xp]=winnt-xp.sif)
declare -A SAIDA_RESP=([win11]=Autounattend.xml [win10]=Autounattend.xml [win7]=Autounattend.xml [xp]=winnt.sif)
declare -A IMAGEM=([win11]="Windows 11 Pro" [win10]="Windows 10 Pro" [win7]="Windows 7 Professional" [xp]="Windows XP")
for so in win11 win10 win7 xp; do
  mkdir -p "$VM/respostas/$so"
  if VARS=$(render "${MODELO[$so]}" "$VM/respostas/$so/${SAIDA_RESP[$so]}" "${IMAGEM[$so]}" 2>"$B_DIR/render-$so.err"); then
    b_teste "kit.resposta.$so" ok "renderizar.py gera ${SAIDA_RESP[$so]} para $so (variaveis: $VARS)"
    # XML bem formado
    case "${SAIDA_RESP[$so]}" in *.xml) python3 -c 'import sys,xml.dom.minidom as m; m.parse(sys.argv[1])' "$VM/respostas/$so/${SAIDA_RESP[$so]}" 2>"$B_DIR/xml-$so.err" \
      && b_teste "kit.xml.$so" ok "O Autounattend de $so e XML bem formado" || b_teste "kit.xml.$so" falha "O Autounattend de $so e XML bem formado" "XML valido" "$(head -c 200 "$B_DIR/xml-$so.err")" ;; esac
  else b_teste "kit.resposta.$so" falha "renderizar.py gera a resposta de $so" "arquivo" "$(tail -n 2 "$B_DIR/render-$so.err" | tr '\n' ' ')"; fi
done

# ---------------- C. discos de resposta e de troca (FAT) e scripts de VM
tem_fat() { command -v mkfs.vfat >/dev/null && command -v mcopy >/dev/null; }
OVMF_C=""; OVMF_CS=""; OVMF_V=""; OVMF_VS=""
for f in /usr/share/OVMF/OVMF_CODE_4M.fd /usr/share/OVMF/OVMF_CODE.fd /usr/share/edk2/ovmf/OVMF_CODE.fd; do [ -f "$f" ] && { OVMF_C=$f; break; }; done
for f in /usr/share/OVMF/OVMF_CODE_4M.secboot.fd /usr/share/OVMF/OVMF_CODE.secboot.fd /usr/share/edk2/ovmf/OVMF_CODE.secboot.fd; do [ -f "$f" ] && { OVMF_CS=$f; break; }; done
for f in /usr/share/OVMF/OVMF_VARS_4M.fd /usr/share/OVMF/OVMF_VARS.fd /usr/share/edk2/ovmf/OVMF_VARS.fd; do [ -f "$f" ] && { OVMF_V=$f; break; }; done
for f in /usr/share/OVMF/OVMF_VARS_4M.ms.fd /usr/share/OVMF/OVMF_VARS.ms.fd /usr/share/edk2/ovmf/OVMF_VARS.secboot.fd; do [ -f "$f" ] && { OVMF_VS=$f; break; }; done

if tem_fat; then
  for so in win11 win10 win7 xp; do
    img=$VM/resposta-$so.img; [ "$so" = xp ] && { rm -f "$img"; mkfs.vfat -C "$img" 1440 >/dev/null 2>&1; } || { rm -f "$img"; truncate -s 16M "$img"; mkfs.vfat -n RESPOSTA "$img" >/dev/null 2>&1; }
    mcopy -i "$img" "$VM/respostas/$so/${SAIDA_RESP[$so]}" "::${SAIDA_RESP[$so]}" 2>/dev/null
    if mdir -i "$img" :: 2>/dev/null | grep -qi "${SAIDA_RESP[$so]%.*}"; then b_teste "vm.resposta-img.$so" ok "Imagem FAT de resposta de $so criada (resposta-$so.img)"; else b_teste "vm.resposta-img.$so" falha "Imagem FAT de resposta de $so" "arquivo dentro da imagem" "ausente"; fi
    # disco de troca: recebe a pasta inventario\ criada pela VM
    t=$VM/troca-$so.img; [ -f "$t" ] || { truncate -s 16M "$t"; mkfs.vfat -n TROCA "$t" >/dev/null 2>&1; }
  done
  # o kit do pos-instalacao e do inventario viaja num disco de kit (scripts do repositorio + coletar.ps1)
  KIT=$VM/kit.img; rm -f "$KIT"; truncate -s 32M "$KIT"; mkfs.vfat -n KIT "$KIT" >/dev/null 2>&1
  mmd -i "$KIT" ::scripts ::gpo ::inventario 2>/dev/null
  for f in "$WIN"/scripts/*; do mcopy -i "$KIT" "$f" "::scripts/$(basename "$f")" 2>/dev/null; done
  mcopy -i "$KIT" "$INV/coletar.ps1" ::inventario/coletar.ps1 2>/dev/null
  for f in "$WIN"/gpo/lgpo/*.txt "$WIN"/gpo/legado/*; do mcopy -i "$KIT" "$f" "::gpo/$(basename "$f")" 2>/dev/null; done
  mdir -i "$KIT" ::inventario 2>/dev/null | grep -qi coletar && b_teste vm.kit-img ok "Disco de kit (scripts, GPO local, coletar.ps1) criado (kit.img)" || b_teste vm.kit-img falha "Disco de kit com coletar.ps1" "arquivo" "ausente"
else
  b_teste vm.imagens pulado "Discos FAT de resposta, kit e troca" "" "" "faltam mkfs.vfat e mcopy (dosfstools, mtools); sem eles, copie as respostas por pendrive"
fi

gera_script() { # so ram_mb firmware(uefi-sb|uefi|bios) tpm(0|1) rede(0|1) iso_var disco_gb
  local so=$1 ram=$2 fw=$3 tpm=$4 rede=$5 gb=$7 f=$VM/qemu-$1.sh
  {
    echo '#!/bin/sh'
    echo "# Gerado por 10-windows.sh. Edite BETA_ISO (caminho da midia do Windows, da prefeitura) e rode. Nada aqui e executado pelo modulo."
    echo "set -eu; cd \"\$(dirname \"\$0\")\""
    echo "ISO=\${BETA_ISO_${so}:?defina BETA_ISO_${so} com o caminho da ISO}"
    echo "[ -f disco-$so.qcow2 ] || qemu-img create -f qcow2 disco-$so.qcow2 ${gb}G"
    echo "KVM=''; [ -w /dev/kvm ] && KVM='-enable-kvm -cpu host' || KVM='-cpu max'"
    local usb="-device qemu-xhci -device usb-tablet"
    [ -f "$VM/resposta-$so.img" ] && [ "$so" != xp ] && usb="$usb -drive file=resposta-$so.img,format=raw,if=none,id=resp -device usb-storage,drive=resp -drive file=kit.img,format=raw,if=none,id=kit -device usb-storage,drive=kit -drive file=troca-$so.img,format=raw,if=none,id=troca -device usb-storage,drive=troca"
    local net="-nic user,model=e1000e"; [ "$rede" = 0 ] && net="-nic none"
    local disco="-drive file=disco-$so.qcow2,if=none,id=d0,format=qcow2 -device nvme,serial=bancada-$so,drive=d0,bootindex=1"
    [ "$fw" = bios ] && disco="-drive file=disco-$so.qcow2,format=qcow2,if=ide"
    local cd="-drive file=\"\$ISO\",media=cdrom,readonly=on"
    case $fw in
      uefi-sb) echo "OVMF_CODE=\${BETA_OVMF_CODE_SB:-$OVMF_CS}; OVMF_VARS=\${BETA_OVMF_VARS_SB:-$OVMF_VS}"
               echo "[ -f \"\$OVMF_CODE\" ] && [ -f \"\$OVMF_VARS\" ] || { echo 'instale o pacote ovmf ou defina BETA_OVMF_CODE_SB e BETA_OVMF_VARS_SB (firmware com Secure Boot e chaves da Microsoft)' >&2; exit 1; }"
               echo "[ -f vars-$so.fd ] || cp \"\$OVMF_VARS\" vars-$so.fd"
               fwargs="-machine q35,smm=on -global driver=cfi.pflash01,property=secure,value=on -drive if=pflash,format=raw,readonly=on,file=\$OVMF_CODE -drive if=pflash,format=raw,file=vars-$so.fd" ;;
      uefi) echo "OVMF_CODE=\${BETA_OVMF_CODE:-$OVMF_C}; OVMF_VARS=\${BETA_OVMF_VARS:-$OVMF_V}"
            echo "[ -f \"\$OVMF_CODE\" ] && [ -f \"\$OVMF_VARS\" ] || { echo 'instale o pacote ovmf ou defina BETA_OVMF_CODE e BETA_OVMF_VARS' >&2; exit 1; }"
            echo "[ -f vars-$so.fd ] || cp \"\$OVMF_VARS\" vars-$so.fd"
            fwargs="-machine q35 -drive if=pflash,format=raw,readonly=on,file=\$OVMF_CODE -drive if=pflash,format=raw,file=vars-$so.fd" ;;
      bios) fwargs="-machine pc" ;;
    esac
    tpmargs=""
    if [ "$tpm" = 1 ]; then
      echo "mkdir -p tpm-$so; swtpm socket --tpmstate dir=tpm-$so --ctrl type=unixio,path=tpm-$so/sock --tpm2 --daemonize"
      tpmargs="-chardev socket,id=chrtpm,path=tpm-$so/sock -tpmdev emulator,id=tpm0,chardev=chrtpm -device tpm-tis,tpmdev=tpm0"
    fi
    extra=""; [ "$so" = xp ] && extra="-fda resposta-xp.img"
    echo "exec qemu-system-x86_64 \$KVM -smp 2 -m $ram $fwargs $tpmargs $disco $cd $usb $net $extra -vga std -boot order=dc"
  } > "$f"
  chmod 700 "$f"
}
gera_script win11 4096 uefi-sb 1 1 ISO 64
gera_script win10 2048 uefi 0 1 ISO 40
gera_script win7 2048 bios 0 0 ISO 30
gera_script xp 512 bios 0 0 ISO 8
b_teste vm.scripts ok "Scripts qemu-win11.sh, qemu-win10.sh, qemu-win7.sh e qemu-xp.sh gerados em $VM (7 e XP sem rede)"
for s in win11 win10 win7 xp; do sh -n "$VM/qemu-$s.sh" 2>/dev/null || b_teste "vm.sintaxe.$s" falha "qemu-$s.sh tem sintaxe valida" "sh -n ok" "erro"; done
[ -n "$OVMF_CS" ] && [ -n "$OVMF_VS" ] || b_teste vm.ovmf info "OVMF com Secure Boot (necessario para o Windows 11)" "" "nao encontrado; instale o pacote ovmf (Debian) ou edk2-ovmf (Fedora); os scripts de win11 ficam sem firmware"

# ---------------- D. importar o que a VM gravou no disco de troca
if [ "$IMPORTAR" = 1 ]; then
  for so in win11 win10 win7 xp; do
    t=$VM/troca-$so.img; [ -f "$t" ] || continue
    D=$B_DIR/troca-$so; rm -rf "$D"; mkdir -p "$D"
    mcopy -s -n -i "$t" ::/inventario "$D/" 2>/dev/null || mcopy -s -n -i "$t" ::/ "$D/" 2>/dev/null
    N=$(find "$D" -name '*.json' | wc -l | tr -d ' ')
    if [ "$N" -eq 0 ]; then b_teste "importar.$so" pulado "Inventario de $so no disco de troca" "" "" "nenhum JSON no disco troca-$so.img (a VM rodou coletar.ps1 -Saida na unidade TROCA?)"; continue; fi
    if python3 "$INV/validar.py" -q "$D" >"$B_DIR/validar-$so.log" 2>&1; then b_teste "importar.$so" ok "coletar.ps1 de $so: $N JSON valido(s) no esquema beta.inventario/v1"
    else b_teste "importar.$so" falha "coletar.ps1 de $so gera JSON valido" "sem erros" "$(tail -n 3 "$B_DIR/validar-$so.log" | tr '\n' ' ')"; fi
    python3 - "$D" <<'PY' > "$B_DIR/inv-$so.txt"
import glob, json, sys
for f in glob.glob(sys.argv[1] + "/**/*.json", recursive=True):
    d = json.load(open(f, encoding="utf-8"))
    print("so=%s %s | cpu_nivel=%s metodo=%s | ram_mb=%s | tpm=%s | secure_boot=%s | avisos=%s" % (
        d["so"].get("nome"), d["so"].get("versao"), d["cpu"].get("nivel_x86_64"), d["cpu"].get("nivel_metodo"), d.get("ram_mb"),
        d["tpm"].get("versao") if d["tpm"].get("presente") else "ausente", d.get("secure_boot"), ",".join(d.get("avisos") or [])))
PY
    b_teste "importar.resumo.$so" info "Resumo do inventario de $so (sem serial)" "" "$(head -c 400 "$B_DIR/inv-$so.txt")"
  done
  b_fim; exit $?
fi

# ---------------- E. passos para a pessoa (cada um com criterio de sucesso)
b_humano 1 win.midia "Obtenha a midia: Windows 11 e 10 (ISO da prefeitura ou de avaliacao da Microsoft; confira os termos) e, se for testar o nivel isolado, 7 e XP (legado, da prefeitura). Exporte BETA_ISO_win11=/caminho/win11.iso (idem win10, win7, xp). Nada disso vai para o repositorio." "Os caminhos das ISOs existem e sha256sum de cada ISO esta anotado no relatorio (o hash, nao o arquivo)."
b_humano 2 win11.instalar "Rode $VM/qemu-win11.sh (4 GB, UEFI com Secure Boot, TPM 2.0 emulado). A instalacao e desatendida; o ingresso no dominio vai falhar de proposito (blob de teste). Espere chegar ao desktop." "Chega ao desktop sem perguntas do Setup; o disco 0 foi particionado em GPT/UEFI; %ProgramData%\\EstacaoBeta\\posinstalacao.log existe (o pacote do catalogo falha de proposito: enderecos .invalid)."
b_humano 3 win11.inventario "Na VM, abra o PowerShell comum (sem administrador) e rode: powershell -ExecutionPolicy Bypass -File <unidade KIT>:\\inventario\\coletar.ps1 -Saida <unidade TROCA>:\\inventario . Desligue a VM. No host: $0 --importar" "O modulo --importar acusa 'JSON valido' para win11 e o resumo mostra RAM 4096 aprox., TPM 2.0 e Secure Boot ligado."
b_humano 4 win11.gpo "Na VM, como administrador: baixe o LGPO.exe do Security Compliance Toolkit da Microsoft (fora do repositorio), copie <KIT>:\\gpo e rode estacao\\windows\\gpo\\aplicar-local.ps1 -LgpoExe <caminho> (o script esta em estacao/windows/gpo/; leve-o pelo disco KIT). Reinicie." "reg query HKLM\\SYSTEM\\CurrentControlSet\\Services\\USBSTOR /v Start mostra 4 (armazenamento USB desligado); Get-SmbServerConfiguration mostra EnableSMB1Protocol False; Get-NetFirewallProfile mostra Enabled True nos tres perfis."
b_humano 5 win11.applocker "Aplique a politica de auditoria do AppLocker (estacao/windows/gpo/applocker/auditoria.xml; so Enterprise/Education aplicam regras). Execute um .exe qualquer de C:\\Users\\<usuario>\\Downloads e abra o Visualizador de Eventos > Aplicativos e Servicos > Microsoft > Windows > AppLocker > EXE e DLL." "Ha um evento 8003 (permitido em modo auditoria, 'would have been blocked') para o .exe. Se a edicao for Pro, anote que o AppLocker nao aplica (isso e o resultado)."
b_humano 6 win10.instalar "Repita 2 e 3 com $VM/qemu-win10.sh (2 GB, UEFI sem TPM obrigatorio) e anote o tempo da instalacao e a RAM livre no desktop (Gerenciador de Tarefas)." "Desktop atingido em 2 GB; JSON do coletar.ps1 valido no --importar; RAM livre anotada."
b_humano 7 win7.isolado "Rode $VM/qemu-win7.sh (SEM rede). Instale com o Autounattend e, ao final, rode <KIT>:\\gpo\\aplicar-isolado.cmd como administrador (defina BETA_ADMIN_IP antes)." "reg query HKLM\\SOFTWARE\\EstacaoBeta\\Isolado mostra a justificativa e a data de saida; a regra de firewall limita a porta 445 ao IP de administracao; o coletar.ps1 acusa o aviso 'nivel_pode_estar_subestimado_so_antigo' ou o nivel correto."
b_humano 8 xp.isolado "Rode $VM/qemu-xp.sh (SEM rede, 512 MB). O winnt.sif vai no disquete A: (metodo do disquete (nao verificado) para o XP; se o Setup nao o ler, use a midia com WINNT.SIF em i386)." "Instalacao desatendida termina; aplicar-isolado.cmd grava a chave do nivel isolado; o XP nao tem BETA Agente (esperado)."
b_humano 9 win.dominio "Com um AD ou Samba/UCS de teste, gere o blob real (djoin /provision ou net offlinejoin, ver estacao/windows/README.md) e refaca a instalacao do win11 com ele (BETA_WIN_BLOB_INGRESSO no ambiente; renderizar.py)." "systeminfo mostra o dominio de teste e gpresult /r lista a GPO Beta-Estacao-Windows aplicada. Sem AD de teste, registre como nao executado."
b_humano 10 win.limpeza "Quando terminar, apague a pasta $VM (contem senhas de teste, discos e imagens de Windows). Liste antes o que apaga: ls -la $VM" "A pasta nao existe mais e nenhum Autounattend.xml renderizado sobra no disco."
b_fim
