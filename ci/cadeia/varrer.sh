#!/bin/sh
# Uso: sh ci/cadeia/varrer.sh [-s SAIDA] [-c CONFIG] [-H] [-g|--gate] [-b|--atualizar-base] [-B BASE] ALVO
#
# Varre ALVO com gitleaks, Grype, Checkov, ShellCheck, hadolint, zizmor e
# actionlint, cada um em contêiner com versão e digest fixados (versoes.env).
# Política (spec seguranca/cadeia-de-software-segura, R4):
#   bloqueia: segredo; CVE crítico/alto COM correção; misconfig alta/crítica;
#             ShellCheck error/warning; hadolint error; zizmor error; actionlint.
#   avisa:    CVE alto SEM correção, médio e baixo, o restante.
# Saída em SAIDA (padrão: diretório temporário): gitleaks.sarif, grype.json,
# checkov.json, shellcheck.json, hadolint.sarif, zizmor.sarif,
# actionlint.json, achados.tsv e resumo.tsv.
# -H  também varre o histórico git do ALVO com gitleaks (gitleaks-historico.sarif).
# -g  modo gate (gate.py): bloqueia só o achado que excede a linha de base (BASE, padrão
#     ci/cadeia/base/achados.json). Segredo e CVE crítico corrigível sempre bloqueiam.
#     O que sumiu da base vira aviso. Achado coberto por [[cadeia.excecoes]] do CONFIG é "isenta".
# -b  regrava a base com os bloqueios atuais (implica -g; não grava se uma ferramenta falhou).
# Código de saída: 0 sem bloqueio; 1 com bloqueio; 2 erro de uso ou de ferramenta.
# Requer Docker e python3. O Grype baixa a base de CVE (rede). Os demais rodam
# com --network none. BETA_CADEIA_OFFLINE=1 usa só a base já em cache.
set -eu
AQUI=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=versoes.env
. "$AQUI/versoes.env"

SAIDA=; CONFIG="$AQUI/permitidos.toml"; HISTORICO=0; GATE=0; ATUALIZAR=0; BASE="$AQUI/base/achados.json"
# Opções longas viram curtas (o getopts do sh não as conhece).
for a in "$@"; do
  shift
  case $a in
    --gate) set -- "$@" -g ;;
    --atualizar-base) set -- "$@" -b ;;
    *) set -- "$@" "$a" ;;
  esac
done
while getopts "s:c:B:Hgb" o; do
  case $o in
    g) GATE=1 ;;
    b) GATE=1; ATUALIZAR=1 ;;
    B) BASE=$OPTARG ;;
    s) SAIDA=$OPTARG ;;
    c) CONFIG=$OPTARG ;;
    H) HISTORICO=1 ;;
    *) sed -n '2,3p' "$0" >&2; exit 2 ;;
  esac
done
shift $((OPTIND - 1))
ALVO=${1:?informe o diretorio ALVO}
[ -d "$ALVO" ] || { echo "ALVO nao e diretorio: $ALVO" >&2; exit 2; }
ALVO=$(cd "$ALVO" && pwd)
[ -f "$CONFIG" ] || { echo "sem config do gitleaks: $CONFIG" >&2; exit 2; }
CONFIG=$(cd "$(dirname "$CONFIG")" && pwd)/$(basename "$CONFIG")
command -v docker >/dev/null || { echo "docker ausente" >&2; exit 2; }
command -v python3 >/dev/null || { echo "python3 ausente" >&2; exit 2; }
[ -n "$SAIDA" ] || SAIDA=$(mktemp -d "${TMPDIR:-/tmp}/beta-cadeia-saida.XXXXXX")
mkdir -p "$SAIDA"
SAIDA=$(cd "$SAIDA" && pwd)
: > "$SAIDA/achados.tsv"
ERROS=0

# Instantâneo: em repositório git, só o que o git versiona ou não ignora
# (evita .venv, target/ e afins), sem os *.plantado. Fora de git, o próprio diretório.
SNAP=
limpar() { [ -z "$SNAP" ] || rm -rf "$SNAP"; }
trap limpar EXIT INT TERM
if [ -e "$ALVO/.git" ] && [ "$(git -C "$ALVO" rev-parse --show-toplevel 2>/dev/null)" = "$ALVO" ]; then
  SNAP=$(mktemp -d "${TMPDIR:-/tmp}/beta-cadeia-snap.XXXXXX")
  # Casos plantados (*.plantado) são dados de teste de ci/cadeia e ficam de fora.
  git -C "$ALVO" ls-files -z -co --exclude-standard --deduplicate -- . ':(exclude,glob)**/*.plantado' |
    (cd "$ALVO" && tar -c --null -T - -f - 2>/dev/null) | tar -x -C "$SNAP" 2>/dev/null || true
  # mktemp -d cria 0700. No Linux, o contêiner sem capacidades (sem CAP_DAC_OVERRIDE) não entra
  # num diretório de outro dono e a ferramenta "varre" 0 bytes e diz que está limpo. No Mac o
  # Docker Desktop ignora a permissão, por isso o defeito só apareceu no runner.
  chmod -R a+rX "$SNAP"
  # Instantâneo vazio é erro, nunca "limpo".
  if [ -z "$(find "$SNAP" -type f | head -1)" ]; then
    echo "ERRO: instantâneo vazio em $SNAP; nada seria varrido" >&2; exit 2
  fi
  FONTE=$SNAP
else
  FONTE=$ALVO
fi

# Contêiner sem rede, somente leitura e sem capacidades. $1 = nome curto.
ct() {
  nome=$1; shift
  docker run --rm --name "beta-cadeia-$nome-$$" --network none --read-only \
    --cap-drop ALL --security-opt no-new-privileges -v "$FONTE:/src:ro" -w /src "$@"
}

# executar FERRAMENTA ARQUIVO STATUS_OK... -- comando... (saída padrão vai ao arquivo)
executar() {
  ferr=$1; arq=$2; shift 2
  oks=
  while [ "$1" != -- ]; do oks="$oks $1"; shift; done
  shift
  st=0
  "$@" > "$SAIDA/$arq" 2> "$SAIDA/$ferr.log" || st=$?
  # Uma ferramenta que não conseguiu ler os arquivos não pode passar como "sem achados".
  if grep -qiE 'permission denied|os error 13|no audit was performed' "$SAIDA/$ferr.log" "$SAIDA/$arq" 2>/dev/null; then
    echo "ERRO: $ferr não conseguiu ler os arquivos (ver $SAIDA/$ferr.log)" >&2
    ERROS=$((ERROS + 1)); return 1
  fi
  for ok in $oks; do [ "$st" = "$ok" ] && return 0; done
  echo "ERRO: $ferr terminou com status $st (ver $SAIDA/$ferr.log)" >&2
  ERROS=$((ERROS + 1))
  return 1
}

classificar() {
  python3 "$AQUI/classificar.py" "$1" "$SAIDA/$2" "$CONFIG" >> "$SAIDA/achados.tsv" ||
    { echo "ERRO: saida invalida de $1" >&2; ERROS=$((ERROS + 1)); }
}

# 1. Segredos
if executar gitleaks gitleaks.sarif 0 -- docker run --rm --name "beta-cadeia-gitleaks-$$" \
     --network none --read-only --cap-drop ALL --security-opt no-new-privileges \
     -v "$FONTE:/src:ro" -v "$CONFIG:/cfg/permitidos.toml:ro" "$IMG_GITLEAKS" \
     dir /src -c /cfg/permitidos.toml -f sarif -r - --exit-code 0 --no-banner --redact; then
  # Caminho do achado relativo ao ALVO.
  sed -i.bak 's#"uri": *"/src/#"uri": "#; s#"uri": *"src/#"uri": "#' "$SAIDA/gitleaks.sarif" && rm -f "$SAIDA/gitleaks.sarif.bak"
  classificar gitleaks gitleaks.sarif
fi
if [ "$HISTORICO" = 1 ]; then
  if executar gitleaks-historico gitleaks-historico.sarif 0 -- docker run --rm \
       --name "beta-cadeia-gitleaks-hist-$$" --network none --cap-drop ALL \
       --security-opt no-new-privileges -e GIT_CONFIG_COUNT=1 \
       -e GIT_CONFIG_KEY_0=safe.directory -e GIT_CONFIG_VALUE_0='*' \
       -v "$ALVO:/src:ro" -v "$CONFIG:/cfg/permitidos.toml:ro" "$IMG_GITLEAKS" \
       git /src -c /cfg/permitidos.toml -f sarif -r - --exit-code 0 --no-banner --redact; then
    classificar gitleaks-historico gitleaks-historico.sarif
  fi
fi

# 2. Dependências (Grype) e configuração (Checkov: Dockerfile, workflows, IaC).
# Grype precisa de rede para a base de CVE; Checkov roda sem rede.
docker volume create beta-cadeia-grype-cache >/dev/null
GRYPE_UPD=true; [ "${BETA_CADEIA_OFFLINE:-0}" = 1 ] && GRYPE_UPD=false
executar grype grype.json 0 -- docker run --rm --name "beta-cadeia-grype-$$" --cap-drop ALL \
  --security-opt no-new-privileges -v "$FONTE:/src:ro" -v beta-cadeia-grype-cache:/cache \
  -e GRYPE_DB_CACHE_DIR=/cache -e GRYPE_DB_AUTO_UPDATE=$GRYPE_UPD -e GRYPE_CHECK_FOR_APP_UPDATE=false \
  "$IMG_GRYPE" dir:/src -o json -q && classificar grype grype.json
# Checkov sai com 1 quando há check falho; 0 sem achados.
executar checkov checkov.json 0 1 -- docker run --rm --name "beta-cadeia-checkov-$$" \
  --network none --read-only --tmpfs /tmp --cap-drop ALL --security-opt no-new-privileges \
  -v "$FONTE:/src:ro" "$IMG_CHECKOV" -d /src -o json --quiet --compact --skip-download \
  && classificar checkov checkov.json

# 3. ShellCheck: *.sh e arquivos com shebang de shell.
(cd "$FONTE" && find . -type f -not -path './.git/*' -print0) | tr '\0' '\n' | sed 's#^\./##' > "$SAIDA/.todos"
: > "$SAIDA/.shells"
while IFS= read -r f; do
  case "$f" in
    *.sh|*.bash) printf '%s\n' "$f" >> "$SAIDA/.shells" ;;
    *.md|*.json|*.png|*.svg|*.lock|*.toml|*.yml|*.yaml|*.py|*.js|*.rs|*.tf|*.txt) ;;
    *) if [ -s "$FONTE/$f" ] && head -c 2 "$FONTE/$f" | grep -q '^#!' 2>/dev/null &&
          head -n 1 "$FONTE/$f" | grep -Eq '^#!.*(/|env +)(ba|da|k|z)?sh( |$)'; then
         printf '%s\n' "$f" >> "$SAIDA/.shells"
       fi ;;
  esac
done < "$SAIDA/.todos"
if [ -s "$SAIDA/.shells" ]; then
  # shellcheck disable=SC2046
  # O ShellCheck sai 1 com achados; o xargs do GNU repassa isso como 123, o do macOS como 1.
  if executar shellcheck shellcheck.json 0 1 123 -- \
       sh -c 'tr "\n" "\0" < "$1" | xargs -0 docker run --rm --name "beta-cadeia-shellcheck-$2" --user "$(id -u):$(id -g)" --network none --read-only --cap-drop ALL --security-opt no-new-privileges -v "$3:/src:ro" -w /src "$4" -f json1' _ "$SAIDA/.shells" "$$" "$FONTE" "$IMG_SHELLCHECK"; then
    classificar shellcheck shellcheck.json
  fi
fi

# 4. hadolint: Dockerfile, Containerfile e *.dockerfile.
grep -E '(^|/)(Dockerfile|Containerfile)([.-][^/]*)?$|\.dockerfile$' "$SAIDA/.todos" > "$SAIDA/.dockerfiles" || true
if [ -s "$SAIDA/.dockerfiles" ]; then
  if executar hadolint hadolint.sarif 0 -- \
       sh -c 'tr "\n" "\0" < "$1" | xargs -0 docker run --rm --name "beta-cadeia-hadolint-$2" --user "$(id -u):$(id -g)" --network none --read-only --cap-drop ALL --security-opt no-new-privileges -v "$3:/src:ro" -w /src "$4" hadolint --no-fail -f sarif' _ "$SAIDA/.dockerfiles" "$$" "$FONTE" "$IMG_HADOLINT"; then
    classificar hadolint hadolint.sarif
  fi
fi

# 5. Workflows do GitHub Actions: zizmor (SHA, permissões, injeção) e actionlint.
grep -E '(^|/)\.github/workflows/[^/]+\.ya?ml$' "$SAIDA/.todos" > "$SAIDA/.workflows" || true
if [ -s "$SAIDA/.workflows" ]; then
  if executar zizmor zizmor.sarif 0 -- ct zizmor "$IMG_ZIZMOR" --offline --no-exit-codes --format sarif .; then
    classificar zizmor zizmor.sarif
  fi
  # actionlint sai 1 com achados; o xargs do GNU repassa como 123.
  if executar actionlint actionlint.json 0 1 123 -- \
       sh -c 'tr "\n" "\0" < "$1" | xargs -0 docker run --rm --name "beta-cadeia-actionlint-$2" --user "$(id -u):$(id -g)" --network none --read-only --cap-drop ALL --security-opt no-new-privileges -v "$3:/src:ro" -w /src "$4" -format "{{json .}}"' _ "$SAIDA/.workflows" "$$" "$FONTE" "$IMG_ACTIONLINT"; then
    classificar actionlint actionlint.json
  fi
fi
rm -f "$SAIDA/.todos" "$SAIDA/.shells" "$SAIDA/.dockerfiles" "$SAIDA/.workflows"

# Resumo
BLOQ=$(awk -F'\t' '$2=="bloqueia"' "$SAIDA/achados.tsv" | wc -l | tr -d ' ')
{
  printf 'ferramenta\tbloqueia\tavisa\n'
  for f in gitleaks gitleaks-historico grype checkov shellcheck hadolint zizmor actionlint; do
    b=$(awk -F'\t' -v f="$f" '$1==f && $2=="bloqueia"' "$SAIDA/achados.tsv" | wc -l | tr -d ' ')
    a=$(awk -F'\t' -v f="$f" '$1==f && $2=="avisa"' "$SAIDA/achados.tsv" | wc -l | tr -d ' ')
    printf '%s\t%s\t%s\n' "$f" "$b" "$a"
  done
} > "$SAIDA/resumo.tsv"
cat "$SAIDA/resumo.tsv"
echo "saida: $SAIDA"
if [ "$ERROS" -gt 0 ]; then echo "FALHA: $ERROS ferramenta(s) com erro" >&2; exit 2; fi
if [ "$GATE" = 1 ]; then
  [ "$ATUALIZAR" = 1 ] && set -- --atualizar-base || set --
  st=0
  python3 "$AQUI/gate.py" --achados "$SAIDA/achados.tsv" --fonte "$FONTE" --base "$BASE" "$@" || st=$?
  if [ "$st" = 0 ]; then echo "OK: gate sem achado novo"; else echo "GATE: bloqueado (status $st)" >&2; fi
  exit "$st"
fi
if [ "$BLOQ" -gt 0 ]; then
  echo "BLOQUEIA: $BLOQ achado(s)" >&2
  awk -F'\t' '$2=="bloqueia" {printf "  %s %s %s %s\n", $1, $3, $4, $5}' "$SAIDA/achados.tsv" | head -20 >&2
  exit 1
fi
echo "OK: nenhum achado bloqueante"
