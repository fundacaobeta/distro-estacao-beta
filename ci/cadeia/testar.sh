#!/bin/sh
# Testes de ci/cadeia. Por padrão roda só o que não usa Docker nem rede.
# BETA_COM_DOCKER=1 roda também os casos plantados contra o varrer.sh (precisa
# de Docker e de rede para a base de CVE do Trivy) e o teste de assinatura
# (precisa de minisign no PATH).
set -eu
AQUI=$(cd "$(dirname "$0")" && pwd)
TMP=$(mktemp -d "${TMPDIR:-/tmp}/beta-cadeia-teste.XXXXXX")
trap 'rm -rf "$TMP"' EXIT INT TERM
falhas=0
ok() { echo "ok   - $1"; }
falha() { echo "FALHA - $1" >&2; falhas=$((falhas + 1)); }

# --- Estático -------------------------------------------------------------
for s in varrer.sh plantar.sh testar.sh sbom.sh reproduzir-deb.sh; do
  [ -f "$AQUI/$s" ] || continue
  if sh -n "$AQUI/$s"; then ok "sintaxe $s"; else falha "sintaxe $s"; fi
done

# Toda imagem do versoes.env está presa por digest sha256 de 64 hex.
if grep -E '^IMG_' "$AQUI/versoes.env" | grep -vqE '@sha256:[0-9a-f]{64}'; then
  falha "imagem sem digest em versoes.env"; else ok "imagens com digest"
fi

# Fixtures: cada caso tem arquivos .plantado e nenhum arquivo escaneável solto.
for c in cve-corrigivel cve-sem-correcao dockerfile acao-sem-sha shell; do
  for conj in plantados limpo; do
    ls "$AQUI/fixtures/$conj/$c"/*.plantado >/dev/null 2>&1 || falha "fixtures/$conj/$c vazio"
  done
done
solto=$(find "$AQUI/fixtures" -type f ! -name '*.plantado' | head -1)
[ -z "$solto" ] && ok "fixtures só com sufixo .plantado" || falha "arquivo solto em fixtures: $solto"

# plantar.sh gera o segredo na hora e não o guarda no repositório.
sh "$AQUI/plantar.sh" plantados "$TMP/p" >/dev/null
[ -f "$TMP/p/segredo/credenciais.env" ] && grep -q '^aws_access_key_id = AKIA' "$TMP/p/segredo/credenciais.env" &&
  ok "plantar.sh gera segredo" || falha "plantar.sh sem segredo"
sh "$AQUI/plantar.sh" plantados "$TMP/p2" segredo >/dev/null
if cmp -s "$TMP/p/segredo/credenciais.env" "$TMP/p2/segredo/credenciais.env"; then
  falha "segredo repetido entre execuções"; else ok "segredo muda a cada execução"
fi
[ -f "$TMP/p/acao-sem-sha/.github/workflows/ci.yml" ] && ok "workflow plantado em .github/workflows" || falha "workflow fora do lugar"
if grep -rqE 'AKIA[A-Z2-7]{16}' --exclude=permitidos.toml --exclude=testar.sh --exclude=ESTUDO.md "$AQUI"; then
  falha "chave com formato AKIA guardada em ci/cadeia"; else ok "sem chave AKIA guardada"
fi

# Lista de permissão: só os dois dados de teste, presos a arquivo e valor.
n=$(grep -c '^\[\[allowlists\]\]' "$AQUI/permitidos.toml")
[ "$n" = 2 ] && grep -q 'AKIAABCDEFGHIJKLMNOP' "$AQUI/permitidos.toml" && grep -q '123\\.456\\.789-09' "$AQUI/permitidos.toml" &&
  ok "permitidos.toml com 2 entradas" || falha "permitidos.toml inesperado"

# Classificador com saídas sintéticas.
cat > "$TMP/t.json" <<'E'
{"Results":[{"Target":"a","Vulnerabilities":[
 {"VulnerabilityID":"CVE-1","Severity":"CRITICAL","PkgName":"p","InstalledVersion":"1","FixedVersion":"2"},
 {"VulnerabilityID":"CVE-2","Severity":"HIGH","PkgName":"p","InstalledVersion":"1"},
 {"VulnerabilityID":"CVE-3","Severity":"MEDIUM","PkgName":"p","InstalledVersion":"1","FixedVersion":"2"}]}]}
E
saida=$(python3 "$AQUI/classificar.py" trivy-fs "$TMP/t.json" | cut -f1-2,4 | tr '\t' ' ' | tr '\n' ';')
[ "$saida" = "trivy-fs bloqueia CVE-1;trivy-fs avisa CVE-2;trivy-fs avisa CVE-3;" ] &&
  ok "classificador: crítico corrigível bloqueia, sem correção e médio avisam" || falha "classificador trivy: $saida"

# --- Docker ---------------------------------------------------------------
if [ "${BETA_COM_DOCKER:-0}" = 1 ]; then
  # esperar CASO STATUS FERRAMENTA CLASSE REGRA
  esperar() {
    caso=$1; status=$2; ferr=$3; classe=$4; regra=$5
    d="$TMP/d-$caso"; rm -rf "$d"
    sh "$AQUI/plantar.sh" plantados "$d" "$caso"
    st=0; sh "$AQUI/varrer.sh" -s "$TMP/s-$caso" "$d" >"$TMP/log-$caso" 2>&1 || st=$?
    if [ "$st" = "$status" ] && awk -F'\t' -v f="$ferr" -v c="$classe" -v r="$regra" \
         '$1==f && $2==c && $4 ~ r {achou=1} END {exit !achou}' "$TMP/s-$caso/achados.tsv"; then
      ok "caso $caso: status $st, $ferr $classe $regra"
    else
      falha "caso $caso: status $st (esperado $status), esperava $ferr $classe $regra"; cat "$TMP/log-$caso" >&2
    fi
  }
  esperar segredo        1 gitleaks     bloqueia 'aws-access-token'
  esperar cve-corrigivel 1 trivy-fs     bloqueia 'CVE-'
  esperar cve-sem-correcao 0 trivy-fs   avisa    'CVE-2024-29415'
  esperar dockerfile     1 trivy-config bloqueia 'DS-0002'
  esperar dockerfile     1 hadolint     bloqueia 'DL3020'
  esperar acao-sem-sha   1 zizmor       bloqueia 'unpinned-uses'
  esperar shell          1 shellcheck   bloqueia 'SC2045'

  sh "$AQUI/plantar.sh" limpo "$TMP/limpo" >/dev/null
  st=0; sh "$AQUI/varrer.sh" -s "$TMP/s-limpo" "$TMP/limpo" >"$TMP/log-limpo" 2>&1 || st=$?
  [ "$st" = 0 ] && ok "conjunto limpo passa" || { falha "conjunto limpo: status $st"; cat "$TMP/log-limpo" >&2; }

  # Exceção da lista de permissão: o valor permitido passa, outro valor no mesmo arquivo não.
  mkdir -p "$TMP/perm/config/ferramentas/tests"
  printf 'chave = "AKIAABCDEFGHIJKLMNOP"\n' > "$TMP/perm/config/ferramentas/tests/test_pacote.py"
  st=0; sh "$AQUI/varrer.sh" -s "$TMP/s-perm" "$TMP/perm" >/dev/null 2>&1 || st=$?
  [ "$st" = 0 ] && ok "valor de teste permitido passa" || falha "valor permitido bloqueou (status $st)"
  printf 'chave = "AKIA%s"\n' "$(LC_ALL=C tr -dc 'A-Z2-7' </dev/urandom | head -c 16)" > "$TMP/perm/config/ferramentas/tests/test_pacote.py"
  st=0; sh "$AQUI/varrer.sh" -s "$TMP/s-perm2" "$TMP/perm" >/dev/null 2>&1 || st=$?
  [ "$st" = 1 ] && ok "outro segredo no mesmo arquivo bloqueia" || falha "outro segredo não bloqueou (status $st)"

  [ -f "$AQUI/testar-sbom.sh" ] && { sh "$AQUI/testar-sbom.sh" || falhas=$((falhas + 1)); }
fi

[ "$falhas" = 0 ] && echo "ci/cadeia: tudo ok" || { echo "ci/cadeia: $falhas falha(s)" >&2; exit 1; }
