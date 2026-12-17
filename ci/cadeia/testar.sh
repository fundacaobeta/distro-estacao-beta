#!/bin/sh
# Testes de ci/cadeia. Por padrão roda só o que não usa Docker nem rede.
# BETA_COM_DOCKER=1 roda também os casos plantados contra o varrer.sh (precisa
# de Docker e de rede para a base de CVE do Grype).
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

# Lista de permissão: chave AWS falsa de teste e chave pública da extensão,
# cada uma presa a regra, arquivo e valor.
# Toda entrada precisa de targetRules (sem ela o gitleaks ignora o arquivo inteiro).
n=$(grep -c '^\[\[allowlists\]\]' "$AQUI/permitidos.toml")
t=$(grep -c '^targetRules *=' "$AQUI/permitidos.toml")
[ "$n" = 3 ] && [ "$t" = "$n" ] && grep -q 'AKIAABCDEFGHIJKLMNOP' "$AQUI/permitidos.toml" &&
  ok "permitidos.toml com 3 entradas presas a regra" || falha "permitidos.toml inesperado"

# Classificador com saídas sintéticas: crítico corrigível bloqueia, sem correção avisa.
cat > "$TMP/g.json" <<'J'
{"matches":[
 {"vulnerability":{"id":"G-1","severity":"Critical","fix":{"state":"fixed","versions":["2"]}},"artifact":{"name":"p","version":"1","locations":[{"path":"/a"}]}},
 {"vulnerability":{"id":"G-2","severity":"High","fix":{"state":"not-fixed","versions":[]}},"artifact":{"name":"p","version":"1","locations":[{"path":"/a"}]}}]}
J
saida=$(python3 "$AQUI/classificar.py" grype "$TMP/g.json" | cut -f2,4 | tr '\t' ' ' | tr '\n' ';')
[ "$saida" = "bloqueia G-1;avisa G-2;" ] && ok "classificador grype" || falha "classificador grype: $saida"
cat > "$TMP/c.json" <<'J'
[{"check_type":"dockerfile","results":{"failed_checks":[
 {"check_id":"CKV_DOCKER_3","severity":null,"file_path":"/D","file_line_range":[1,2],"check_name":"u"},
 {"check_id":"CKV_DOCKER_2","severity":null,"file_path":"/D","file_line_range":[1,2],"check_name":"h"}]}}]
J
saida=$(python3 "$AQUI/classificar.py" checkov "$TMP/c.json" | cut -f2,4 | tr '\t' ' ' | tr '\n' ';')
[ "$saida" = "bloqueia CKV_DOCKER_3;avisa CKV_DOCKER_2;" ] && ok "classificador checkov" || falha "classificador checkov: $saida"

# Exceções do gate (classificar.py): laboratório e testes ficam isentos de CKV_DOCKER_3,
# produto bloqueia, o trecho sem FROM sai do hadolint e toda exceção tem motivo.
cat > "$TMP/e.json" <<'J'
[{"check_type":"dockerfile","results":{"failed_checks":[
 {"check_id":"CKV_DOCKER_3","severity":null,"file_path":"/lab/dns/Dockerfile","file_line_range":[1,2],"check_name":"u"},
 {"check_id":"CKV_DOCKER_3","severity":null,"file_path":"/estacao/politicas/rede/testes/Dockerfile","file_line_range":[1,2],"check_name":"u"},
 {"check_id":"CKV_DOCKER_3","severity":null,"file_path":"/alicerce/senhas/lab/Dockerfile.bw","file_line_range":[1,2],"check_name":"u"},
 {"check_id":"CKV_DOCKER_3","severity":null,"file_path":"/estacao/imagens/debian/Containerfile","file_line_range":[1,2],"check_name":"u"},
 {"check_id":"CKV_DOCKER_3","severity":null,"file_path":"/alicerce/identidade/laboratorio-ad/dc/Dockerfile","file_line_range":[1,2],"check_name":"u"}]}}]
J
saida=$(python3 "$AQUI/classificar.py" checkov "$TMP/e.json" "$AQUI/permitidos.toml" | cut -f2 | tr '\n' ';')
[ "$saida" = "isenta;isenta;isenta;bloqueia;bloqueia;" ] && ok "CKV_DOCKER_3: lab e testes isentos, produto bloqueia" || falha "isenção de Dockerfile: $saida"
cat > "$TMP/h.sarif" <<'J'
{"runs":[{"results":[{"ruleId":"DL3061","level":"error","message":{"text":"m"},"locations":[{"physicalLocation":{"artifactLocation":{"uri":"estacao/instalador/firstboot/Containerfile.trecho"},"region":{"startLine":4}}}]},
 {"ruleId":"DL3061","level":"error","message":{"text":"m"},"locations":[{"physicalLocation":{"artifactLocation":{"uri":"estacao/imagens/debian/Containerfile"},"region":{"startLine":4}}}]}]}]}
J
saida=$(python3 "$AQUI/classificar.py" hadolint "$TMP/h.sarif" "$AQUI/permitidos.toml" | cut -f2 | tr '\n' ';')
[ "$saida" = "isenta;bloqueia;" ] && ok "Containerfile.trecho isento do hadolint" || falha "isenção do trecho: $saida"
printf '[[cadeia.excecoes]]\nferramenta = "checkov"\nregra = "*"\ncaminho = "x"\n' > "$TMP/sem-motivo.toml"
if python3 "$AQUI/classificar.py" checkov "$TMP/e.json" "$TMP/sem-motivo.toml" >/dev/null 2>&1; then
  falha "exceção sem motivo aceita"; else ok "exceção sem motivo é recusada"
fi

# gate.py com achados sintéticos: base, achado novo, deslocamento de linha, ganho e bloqueio permanente.
G="$TMP/gate"; mkdir -p "$G/src"
printf 'a=1\ncd /x\nb=2\n' > "$G/src/a.sh"
printf 'shellcheck\tbloqueia\tsrc/a.sh:2\tSC2164\twarning\tcd\n' > "$G/achados.tsv"
gate() { python3 "$AQUI/gate.py" --achados "$G/achados.tsv" --fonte "$G" --base "$G/base.json" "$@"; }
gate --atualizar-base >/dev/null && grep -q '"SC2164"' "$G/base.json" && ! grep -q '"linha"' "$G/base.json" &&
  ok "gate: base gravada sem número de linha" || falha "gate: base"
gate >/dev/null 2>&1 && ok "gate: achado da base passa" || falha "gate: achado da base bloqueou"
printf 'novo=0\na=1\ncd /x\nb=2\n' > "$G/src/a.sh"
printf 'shellcheck\tbloqueia\tsrc/a.sh:3\tSC2164\twarning\tcd\n' > "$G/achados.tsv"
gate >/dev/null 2>&1 && ok "gate: achado que mudou de linha continua na base" || falha "gate: deslocamento de linha bloqueou"
printf 'shellcheck\tbloqueia\tsrc/a.sh:3\tSC2164\twarning\tcd\nshellcheck\tbloqueia\tsrc/a.sh:1\tSC2034\twarning\tnovo\n' > "$G/achados.tsv"
st=0; gate >/dev/null 2>"$TMP/gate.err" || st=$?
[ "$st" = 1 ] && grep -q 'NOVO shellcheck src/a.sh:1 SC2034' "$TMP/gate.err" && ok "gate: achado novo bloqueia" || falha "gate: achado novo (status $st)"
printf 'shellcheck\tbloqueia\tsrc/a.sh:3\tSC2164\twarning\tcd\nshellcheck\tbloqueia\tsrc/a.sh:3\tSC2164\twarning\tcd\n' > "$G/achados.tsv"
st=0; gate >/dev/null 2>&1 || st=$?
[ "$st" = 1 ] && ok "gate: segunda ocorrência igual bloqueia" || falha "gate: multiconjunto (status $st)"
: > "$G/achados.tsv"
st=0; gate >/dev/null 2>"$TMP/gate.err" || st=$?
[ "$st" = 0 ] && grep -q 'AVISO: 1 achado' "$TMP/gate.err" && ok "gate: achado que sumiu gera aviso" || falha "gate: ganho (status $st)"
printf 'gitleaks\tbloqueia\tsrc/a.sh:1\taws-access-token\terror\ts\ngrype\tbloqueia\tp\tGHSA-x\tCRITICAL\tp\n' > "$G/achados.tsv"
st=0; gate --atualizar-base >/dev/null 2>&1 || st=$?
[ "$st" = 1 ] && ! grep -q 'aws-access-token\|GHSA-x' "$G/base.json" && ok "gate: segredo e CVE nunca entram na base e sempre bloqueiam" || falha "gate: bloqueio permanente (status $st)"
python3 - "$AQUI/permitidos.toml" <<'PY' && ok "permitidos.toml: toda exceção tem motivo" || falha "permitidos.toml: exceção sem motivo"
import sys, tomllib
e = tomllib.load(open(sys.argv[1], "rb"))["cadeia"]["excecoes"]
assert e and all(all(str(x.get(k, "")).strip() for k in ("ferramenta", "regra", "caminho", "motivo")) for x in e)
PY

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
  # CA2 seguranca/cadeia-de-software-segura [conteiner]. Grype usa GHSA:
  # GHSA-2p57-rm9w-gvfp é o CVE-2024-29415.
  esperar segredo          1 gitleaks   bloqueia 'aws-access-token'
  esperar cve-corrigivel   1 grype      bloqueia 'GHSA-'
  esperar cve-sem-correcao 0 grype      avisa    'GHSA-2p57-rm9w-gvfp'
  esperar dockerfile       1 checkov    bloqueia 'CKV_DOCKER_3'
  esperar dockerfile       1 hadolint   bloqueia 'DL3020'
  esperar acao-sem-sha     1 zizmor     bloqueia 'unpinned-uses'
  esperar acao-sem-sha     1 checkov    bloqueia 'CKV2_GHA_1'
  esperar shell            1 shellcheck bloqueia 'SC2045'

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

  # Gate por linha de base (varrer.sh --gate): o shell plantado bloqueia sem base, passa
  # depois de gravar a base e o segredo continua bloqueando mesmo com a base.
  d="$TMP/d-gate"; rm -rf "$d"; sh "$AQUI/plantar.sh" plantados "$d" shell
  st=0; sh "$AQUI/varrer.sh" --gate -B "$TMP/base-gate.json" -s "$TMP/s-g0" "$d" >/dev/null 2>&1 || st=$?
  [ "$st" = 2 ] && ok "gate sem base: erro (status 2)" || falha "gate sem base: status $st"
  st=0; sh "$AQUI/varrer.sh" --atualizar-base -B "$TMP/base-gate.json" -s "$TMP/s-g1" "$d" >/dev/null 2>&1 || st=$?
  [ "$st" = 0 ] && grep -q SC2045 "$TMP/base-gate.json" && ok "gate: --atualizar-base grava a base" || falha "gate: atualizar base (status $st)"
  st=0; sh "$AQUI/varrer.sh" --gate -B "$TMP/base-gate.json" -s "$TMP/s-g2" "$d" >/dev/null 2>&1 || st=$?
  [ "$st" = 0 ] && ok "gate: achado da base passa" || falha "gate: achado da base (status $st)"
  printf 'for f in $(ls /tmp); do echo $f; done\n' > "$d/shell/novo.sh"
  st=0; sh "$AQUI/varrer.sh" --gate -B "$TMP/base-gate.json" -s "$TMP/s-g3" "$d" >/dev/null 2>&1 || st=$?
  [ "$st" = 1 ] && ok "gate: achado novo de shell bloqueia" || falha "gate: achado novo (status $st)"
  rm -f "$d/shell/novo.sh"
  sh "$AQUI/plantar.sh" plantados "$d" segredo
  st=0; sh "$AQUI/varrer.sh" --gate -B "$TMP/base-gate.json" -s "$TMP/s-g4" "$d" >/dev/null 2>&1 || st=$?
  [ "$st" = 1 ] && ok "gate: segredo bloqueia mesmo com base" || falha "gate: segredo (status $st)"

  # T3: SBOM, cargo-audit/deny e minisign com chave efêmera verificada sem rede.
  st=0; sh "$AQUI/sbom.sh" -s "$TMP/sbom" >"$TMP/log-sbom" 2>&1 || st=$?
  if [ "$st" = 0 ] && grep -q 'assinatura verificada sem rede' "$TMP/log-sbom" &&
     grep -q 'SBOM alterado rejeitado' "$TMP/log-sbom" && [ ! -e "$TMP/sbom/beta-teste.key" ]; then
    ok "sbom.sh: SBOM assinado e verificado offline"
  else
    falha "sbom.sh: status $st"; cat "$TMP/log-sbom" >&2
  fi
fi

[ "$falhas" = 0 ] && echo "ci/cadeia: tudo ok" || { echo "ci/cadeia: $falhas falha(s)" >&2; exit 1; }
