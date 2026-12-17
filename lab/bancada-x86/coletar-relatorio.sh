#!/usr/bin/env bash
# Reune os resultados de uma execucao da bancada num .tar.gz com manifest.json e sha256 de cada arquivo.
# NAO ENVIA NADA. Quem decide se e como enviar e a pessoa, pelo canal combinado com o dono (instrucoes no fim).
#
# Uso: lab/bancada-x86/coletar-relatorio.sh [--execucao ID] [--rotulo ETIQUETA] [--lista]
#   --execucao ID   execucao a empacotar (padrao: a atual, em saida/.atual)
#   --rotulo TXT    etiqueta da maquina SEM dado pessoal, ex.: E2-notebook-02 (letras, digitos, . _ -; ate 40)
#   --lista         so mostra o que entraria e roda a checagem de privacidade; nao cria o arquivo
# Entram: os *.jsonl (beta.bancada/v1), preparar.txt e uma lista fixa de resumos sem dados pessoais.
# Nao entram: backups de /etc, discos, imagens, logs brutos, chaves, nem qualquer pasta inteira.
# A checagem de privacidade (validar_bancada.py --privacidade e --texto) recusa e-mail, MAC, /home/<nome> e IPv4 publico.
set -u
AQUI=$(cd "$(dirname "$0")" && pwd)
BASE=${BANCADA_SAIDA_BASE:-$AQUI/saida}
EXEC=""; ROTULO=""; SO_LISTA=0
while [ $# -gt 0 ]; do case "$1" in
  --execucao) EXEC=$2; shift 2 ;;
  --rotulo) ROTULO=$2; shift 2 ;;
  --lista) SO_LISTA=1; shift ;;
  -h|--help) sed -n '2,12p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
  *) echo "opcao desconhecida: $1" >&2; exit 2 ;;
esac; done
[ -n "$EXEC" ] || EXEC=$(cat "$BASE/.atual" 2>/dev/null)
[ -n "$EXEC" ] && [ -d "$BASE/$EXEC" ] || { echo "nao achei a execucao (rode preparar.sh e os modulos antes). Pasta: $BASE" >&2; exit 1; }
case "$ROTULO" in ""|*[!A-Za-z0-9._-]*) [ -z "$ROTULO" ] || { echo "rotulo invalido: use letras, digitos, ponto, sublinhado e hifen" >&2; exit 2; } ;; esac
[ "${#ROTULO}" -le 40 ] || { echo "rotulo com mais de 40 caracteres" >&2; exit 2; }
D=$BASE/$EXEC

# lista fixa do que pode entrar alem dos .jsonl da raiz da execucao
EXTRAS="preparar.txt
01-inventario/inventario-anonimo.json
01-inventario/comparacao.tsv
03-rede/rede.tsv
06-wine/matriz.tsv
07-agente/ram.tab
09-artcraft/resumo.tsv
09-artcraft/sanitizado-saida/office.jsonl
09-artcraft/pkgs/pacotes.json
10-windows/inv-win11.txt
10-windows/inv-win10.txt
10-windows/inv-win7.txt
10-windows/inv-xp.txt"
LISTA=$(mktemp); trap 'rm -f "$LISTA"' EXIT
( cd "$D" && ls ./*.jsonl 2>/dev/null | sed 's|^\./||'; ) >> "$LISTA"
for e in $EXTRAS; do [ -f "$D/$e" ] && echo "$e" >> "$LISTA"; done
sort -u "$LISTA" -o "$LISTA"
[ -s "$LISTA" ] || { echo "nada para empacotar em $D" >&2; exit 1; }

echo "Execucao: $EXEC ${ROTULO:+(rotulo $ROTULO)}"
echo "Arquivos que entram:"
while IFS= read -r f; do printf '  %8s bytes  %s\n' "$(wc -c < "$D/$f" | tr -d ' ')" "$f"; done < "$LISTA"

# ---- privacidade e esquema
ERROS=0
JSONLS=$(grep -E '^[^/]+\.jsonl$' "$LISTA" | tr '\n' ' ')
# (nomes fixos, sem espaco; roda dentro da pasta da execucao)
# shellcheck disable=SC2086
( cd "$D" && python3 "$AQUI/validar_bancada.py" --privacidade --exigir-ambiente $JSONLS ) || ERROS=1
TEXTOS=$(grep -vE '^[^/]+\.jsonl$' "$LISTA" | tr '\n' ' ')
# shellcheck disable=SC2086
[ -z "$TEXTOS" ] || ( cd "$D" && python3 "$AQUI/validar_bancada.py" --texto $TEXTOS ) || ERROS=1
if [ "$ERROS" -ne 0 ]; then
  echo "RECUSADO: ha erro de esquema ou possivel dado pessoal (acima). Corrija ou remova o arquivo da execucao e rode de novo. Nada foi criado." >&2
  exit 1
fi
[ "$SO_LISTA" = 1 ] && { echo "(--lista) nada foi criado."; exit 0; }

# ---- empacota
NOME="bancada-$EXEC${ROTULO:+-$ROTULO}"
ST=$(mktemp -d); trap 'rm -f "$LISTA"; rm -rf "$ST"' EXIT
mkdir -p "$ST/$NOME"
while IFS= read -r f; do mkdir -p "$ST/$NOME/$(dirname "$f")"; cp "$D/$f" "$ST/$NOME/$f"; done < "$LISTA"
python3 - "$ST/$NOME" "$EXEC" "$ROTULO" <<'PY'
import datetime, hashlib, json, os, sys
raiz, execucao, rotulo = sys.argv[1:4]
arq, mods, amb = [], {}, None
for r, _d, fs in sorted(os.walk(raiz)):
    for f in sorted(fs):
        p = os.path.join(r, f)
        if f == "manifest.json":
            continue
        rel = os.path.relpath(p, raiz)
        arq.append({"caminho": rel, "bytes": os.path.getsize(p), "sha256": hashlib.sha256(open(p, "rb").read()).hexdigest()})
        if f.endswith(".jsonl") and os.sep not in rel:
            c = {"ok": 0, "falha": 0, "pulado": 0, "info": 0, "humano": 0}
            for l in open(p, encoding="utf-8"):
                if not l.strip():
                    continue
                o = json.loads(l)
                if o["tipo"] == "ambiente" and (amb is None or f == "preparar.jsonl"):
                    amb = o["ambiente"]
                if o["tipo"] == "teste":
                    c[o["resultado"]] += 1
            mods[f[:-6]] = c
json.dump({"esquema": "beta.bancada.relatorio/v1", "execucao": execucao, "rotulo": rotulo or None,
           "criado_utc": datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
           "ambiente": amb, "modulos": mods, "arquivos": arq,
           "aviso": "Sem dado pessoal: checado por validar_bancada.py --privacidade. Nada foi enviado automaticamente."},
          open(os.path.join(raiz, "manifest.json"), "w"), indent=1, ensure_ascii=False)
PY
OUT=$BASE/$NOME.tar.gz
tar -C "$ST" -czf "$OUT" "$NOME"
( cd "$BASE" && { sha256sum "$NOME.tar.gz" 2>/dev/null || shasum -a 256 "$NOME.tar.gz"; } > "$NOME.tar.gz.sha256" )
echo
echo "Criado: ${OUT#$AQUI/../../}"
echo "sha256: $(cut -d' ' -f1 "$OUT.sha256")"
cat <<FIM

COMO ENVIAR (a bancada nao envia nada sozinha):
  1. Abra o arquivo e confira: tar -tzf $OUT   e   tar -xzOf $OUT $NOME/manifest.json
  2. Mande o .tar.gz E o .sha256 ao dono do projeto pelo canal combinado com ele (por exemplo, o anexo da
     issue de discussao do laboratorio no GitHub ou o e-mail/pasta que ele indicou). Se o canal for publico,
     leia antes o conteudo: ele traz modelo de CPU, RAM, versao do kernel e resultados, sem nome, serial ou rede.
  3. Diga no envio a etiqueta da maquina (${ROTULO:-sem rotulo}), qual era a faixa do laboratorio (E1 a E5) e se a
     maquina era fisica ou VM. Quem recebe confere o sha256 antes de abrir.
FIM
