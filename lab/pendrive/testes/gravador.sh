#!/usr/bin/env bash
# Testes do gravador seguro, sem tocar em dispositivo real: dispositivos simulados (fixture:), arquivos de imagem,
# disco virtual (hdiutil no macOS, losetup no Linux como root) e, no macOS, uma consulta SO DE LEITURA ao disco interno.
# Uso: testes/gravador.sh            (assinatura so e testada se houver minisign)
#      BETA_PENDRIVE_SO_RECUSAS=1 testes/gravador.sh    (so os testes de recusa, que nao gravam em lugar nenhum)
set -u
AQUI=$(cd "$(dirname "$0")/.." && pwd)
G="$AQUI/preparar-pendrive.sh"
T=$(mktemp -d "${TMPDIR:-/tmp}/beta-pendrive-teste.XXXXXX")
trap 'rm -rf "$T"' EXIT
export BETA_PENDRIVE_RESERVA_MIB=40 BETA_PENDRIVE_FOLGA_MIB=3 BETA_PENDRIVE_BOOT_MIN_MIB=40
falhas=0; total=0
espera() { # rc-esperado descricao comando...
  esp=$1; desc=$2; shift 2
  saida=$("$@" 2>&1); rc=$?
  total=$((total + 1))
  if [ "$rc" = "$esp" ]; then echo "  ok    $desc (rc=$rc)"; else echo "  FALHA $desc: esperado rc=$esp, obtido rc=$rc"; echo "$saida" | tail -5 | sed 's/^/        /'; falhas=$((falhas + 1)); fi
  ULTIMA=$saida
}
contem() { total=$((total + 1)); if echo "$ULTIMA" | grep -q "$1"; then echo "  ok    mensagem contem: $1"; else echo "  FALHA mensagem sem: $1"; falhas=$((falhas + 1)); fi; }

mkdir -p "$T/p"; bash "$AQUI/testes/gerar-fixtures.sh" "$T/p" >/dev/null || { echo "falha ao gerar fixtures"; exit 1; }
SEM=""; TEM_MS=0
if command -v minisign >/dev/null 2>&1; then TEM_MS=1; CH="--chave-publica $T/p/teste.pub"; else SEM="--sem-assinatura"; CH=""; fi

disp() { # nome json
  printf '%s\n' "$2" > "$T/$1.json"
}
BOM='{"disco_inteiro":true,"marca":"Marca","modelo":"Pendrive Teste","tamanho_bytes":64000000000,"usb":true,"interno":false,"removivel":true,"virtual":false,"somente_leitura":false,"barramento":"usb"}'
disp bom "$BOM"
disp interno "$(echo "$BOM" | sed 's/"usb":true,"interno":false,"removivel":true/"usb":false,"interno":true,"removivel":false/;s/"barramento":"usb"/"barramento":"nvme"/')"
disp sistema "$(echo "$BOM" | sed 's/"barramento":"usb"/"barramento":"usb","montagens":["\/"],"sistema":true/')"
disp sistema-volumes "$(echo "$BOM" | sed 's/"barramento":"usb"/"barramento":"usb","montagens":["\/System\/Volumes\/Data"]/')"
disp pequeno "$(echo "$BOM" | sed 's/64000000000/8000000/')"
disp enorme "$(echo "$BOM" | sed 's/64000000000/4000000000000/')"
disp particao "$(echo "$BOM" | sed 's/"disco_inteiro":true/"disco_inteiro":false/')"
disp virtual "$(echo "$BOM" | sed 's/"virtual":false/"virtual":true/')"
disp nao-removivel "$(echo "$BOM" | sed 's/"removivel":true/"removivel":false/')"
disp protegido "$(echo "$BOM" | sed 's/"somente_leitura":false/"somente_leitura":true/')"
disp setor4k "$(echo "$BOM" | sed 's/"barramento":"usb"/"barramento":"usb","setor_logico":4096/')"

# CA5 laboratorio/pendrives-de-teste
echo "== Recusas e confirmacao (simulacao, nenhum dispositivo real)"
base="--pasta $T/p $CH $SEM --simular"
# shellcheck disable=SC2086
{
espera 0 "pendrive simulado valido, identificador digitado certo" bash -c "echo 'fixture:$T/bom.json' | bash '$G' $base --dispositivo 'fixture:$T/bom.json'"
contem "SIMULACAO CONCLUIDA"
espera 4 "identificador digitado errado" bash -c "echo '/dev/sdb' | bash '$G' $base --dispositivo 'fixture:$T/bom.json'"
contem "nao confere"
espera 4 "identificador vazio (Enter)" bash -c "echo '' | bash '$G' $base --dispositivo 'fixture:$T/bom.json'"
for caso in interno sistema sistema-volumes pequeno enorme particao virtual nao-removivel protegido setor4k; do
  espera 3 "recusa: $caso" bash -c "echo 'fixture:$T/$caso.json' | bash '$G' $base --dispositivo 'fixture:$T/$caso.json'"
  contem "RECUSADO"
done
espera 3 "disco interno nao e aceito nem com o identificador certo" bash -c "echo 'fixture:$T/interno.json' | bash '$G' $base --dispositivo 'fixture:$T/interno.json'"
contem "disco interno"
espera 3 "o disco do sistema (montado em /) e recusado" bash -c "echo 'fixture:$T/sistema.json' | bash '$G' $base --dispositivo 'fixture:$T/sistema.json'"
contem "sistema operacional"
espera 2 "fixture nunca vira alvo de gravacao com --executar" bash "$G" --pasta "$T/p" $CH $SEM --executar --dispositivo "fixture:$T/bom.json"
espera 2 "--sem-assinatura recusado com --executar em dispositivo" bash "$G" --pasta "$T/p" --sem-assinatura --executar --dispositivo /dev/sdz
espera 2 "sem --simular nem --executar o padrao e simular, mas falta o alvo" bash "$G" --pasta "$T/p" $CH $SEM
espera 2 "--url sem https" bash "$G" --url http://exemplo.invalido/ $CH $SEM --dispositivo /dev/sdz
}

echo "== Hash errado, arquivo ausente, manifesto adulterado"
cp -R "$T/p" "$T/h"
printf 'x' >> "$T/h/debian-lite.raiz.squashfs"
espera 6 "hash errado (arquivo adulterado)" bash -c "echo 'fixture:$T/bom.json' | bash '$G' --pasta '$T/h' $CH $SEM --simular --dispositivo 'fixture:$T/bom.json'"
contem "sha256 DIFERENTE"
cp -R "$T/p" "$T/h2"; printf 'x' >> "$T/h2/fedora-bootc-lite.raiz.squashfs.parte-001"
espera 6 "hash errado numa parte" bash -c "echo 'fixture:$T/bom.json' | bash '$G' --pasta '$T/h2' $CH $SEM --simular --dispositivo 'fixture:$T/bom.json'"
cp -R "$T/p" "$T/h3"; rm "$T/h3/alma-atomic-lite.initrd.img"
espera 6 "arquivo ausente" bash -c "echo 'fixture:$T/bom.json' | bash '$G' --pasta '$T/h3' $CH $SEM --simular --dispositivo 'fixture:$T/bom.json'"
cp -R "$T/p" "$T/h4"; sed -i.bak 's/"esquema": "beta.pendrive\/v2"/"esquema": "beta.pendrive\/v1"/' "$T/h4/manifesto.json"
espera 6 "manifesto no esquema antigo (v1, com live) e recusado" bash -c "echo 'fixture:$T/bom.json' | bash '$G' --pasta '$T/h4' $CH $SEM --simular --dispositivo 'fixture:$T/bom.json'"
cp -R "$T/p" "$T/h5"; python3 - "$T/h5/manifesto.json" <<'PYX'
import json,sys
m=json.load(open(sys.argv[1])); m["candidatas"][0]["boot"]["args"]=m["candidatas"][0]["boot"]["args"].replace("fstab=no","")
json.dump(m,open(sys.argv[1],"w"))
PYX
espera 6 "manifesto sem os argumentos de isolamento dos discos internos" bash -c "echo 'fixture:$T/bom.json' | bash '$G' --pasta '$T/h5' $CH $SEM --simular --dispositivo 'fixture:$T/bom.json'"
espera 2 "--entrada-padrao so vale com --alvo-arquivo" bash "$G" --pasta "$T/p" $CH $SEM --simular --dispositivo /dev/sdz --entrada-padrao debian-lite

# CA4 laboratorio/pendrives-de-teste [conteiner] (hash errado roda sempre; assinatura so com minisign)
if [ "$TEM_MS" = 1 ]; then
  echo "== Assinatura minisign"
  cp -R "$T/p" "$T/a"; sed -i.bak 's/"versao": "teste-1"/"versao": "teste-2"/' "$T/a/manifesto.json"
  espera 6 "manifesto alterado depois de assinado" bash -c "echo 'fixture:$T/bom.json' | bash '$G' --pasta '$T/a' $CH --simular --dispositivo 'fixture:$T/bom.json'"
  contem "INVALIDA"
  cp -R "$T/p" "$T/b"; rm "$T/b/manifesto.json.minisig"
  espera 6 "manifesto sem assinatura" bash -c "echo 'fixture:$T/bom.json' | bash '$G' --pasta '$T/b' $CH --simular --dispositivo 'fixture:$T/bom.json'"
  minisign -G -W -f -p "$T/outra.pub" -s "$T/outra.key" >/dev/null
  espera 6 "assinatura de outra chave" bash -c "echo 'fixture:$T/bom.json' | bash '$G' --pasta '$T/p' --chave-publica '$T/outra.pub' --simular --dispositivo 'fixture:$T/bom.json'"
else
  echo "  pulou: testes de assinatura (minisign nao instalado; rodam no teste em contêiner)"
fi

if [ "$(uname -s)" = Darwin ]; then
  echo "== macOS: o disco interno real (so leitura de informacao)"
  espera 3 "recusa /dev/disk0 (disco do sistema, interno)" bash -c "echo /dev/disk0 | bash '$G' --pasta '$T/p' $CH $SEM --simular --dispositivo /dev/disk0"
  contem "RECUSADO"
  # o volume sintetizado que contem o "/" tambem e recusado
  raiz=$(diskutil info -plist / | plutil -extract ParentWholeDisk raw - 2>/dev/null)
  [ -n "$raiz" ] && espera 3 "recusa /dev/$raiz (dono do /)" bash -c "echo /dev/$raiz | bash '$G' --pasta '$T/p' $CH $SEM --simular --dispositivo /dev/$raiz"
fi

if [ "${BETA_PENDRIVE_SO_RECUSAS:-0}" != 1 ]; then
  pode=0
  [ "$(uname -s)" = Darwin ] && pode=1
  [ "$(uname -s)" = Linux ] && [ "$(id -u)" = 0 ] && pode=1
  if [ "$pode" = 1 ]; then
    echo "== Gravacao num disco virtual (arquivo de imagem), com verificacao"
    TAM_ALVO=200
    espera 0 "grava e verifica no alvo-arquivo" bash "$G" --pasta "$T/p" $CH $SEM --alvo-arquivo "$T/alvo.img" --tamanho-alvo-mib $TAM_ALVO --executar
    contem "PRONTO"
    contem "sha256 confere"
    total=$((total + 1))
    if python3 "$AQUI/lib/gpt.py" mostrar "$T/alvo.img" --tamanho-bytes $((TAM_ALVO * 1024 * 1024)) 2>/dev/null | awk -F'\t' '{print $1}' | paste -sd, - | grep -q '^BETA-BOOT,BETA-RES$'; then
      echo "  ok    tabela GPT com BETA-BOOT e BETA-RES"; else echo "  FALHA tabela GPT"; falhas=$((falhas + 1)); fi
  else
    echo "  pulou: gravacao em disco virtual (precisa de macOS ou de Linux como root)"
  fi
fi

echo
if [ "$falhas" -eq 0 ]; then echo "gravador: $total verificacoes, todas ok"; else echo "gravador: $falhas falha(s) em $total verificacoes" >&2; exit 1; fi
