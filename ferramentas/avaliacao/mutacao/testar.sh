#!/bin/sh
# Prova o mecanismo de mutacao com uma bateria de fixture (CA4): uma mutacao morre, outra sobrevive,
# uma e inaplicavel, e a arvore de origem nao muda. Sem rede, sem Docker.
set -eu
AQUI=$(cd "$(dirname "$0")" && pwd)
RAIZ=$(cd "$AQUI/../../.." && pwd)
PY=python3; [ -x "$RAIZ/.venv/bin/python" ] && PY="$RAIZ/.venv/bin/python"
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
falha() { echo "FALHA: $*" >&2; exit 1; }
mkdir -p "$T/raiz/fix"
printf 'deny a\ndeny b\n# deny c\n' > "$T/raiz/fix/regras.txt"
# a bateria so confere a regra "a": mutar "b" nao e visto
printf '#!/bin/sh\ngrep -q "^deny a$" fix/regras.txt\n' > "$T/raiz/fix/bateria.sh"
printf '#!/bin/sh\nexit 1\n' > "$T/raiz/fix/quebrada.sh"
cat > "$T/def.json" <<'J'
{"baterias": [
 {"nome": "fix", "copiar": ["fix"], "comando": "sh fix/bateria.sh", "timeout_s": 20, "mutacoes": [
  {"id": "troca-a", "arquivo": "fix/regras.txt", "regra": "a", "descricao": "deny a vira allow a", "procurar": "deny a", "trocar": "allow a"},
  {"id": "apaga-a", "arquivo": "fix/regras.txt", "regra": "a", "descricao": "regra a apagada", "procurar": "deny a", "trocar": "", "apagar_linha": true},
  {"id": "troca-b", "arquivo": "fix/regras.txt", "regra": "b", "descricao": "deny b vira allow b", "procurar": "deny b", "trocar": "allow b"},
  {"id": "so-comentario", "arquivo": "fix/regras.txt", "regra": "c", "descricao": "so existe em comentario", "procurar": "deny c", "trocar": "allow c"},
  {"id": "sumiu", "arquivo": "fix/regras.txt", "regra": "d", "descricao": "trecho inexistente", "procurar": "deny d", "trocar": "allow d"}]},
 {"nome": "quebrada", "copiar": ["fix"], "comando": "sh fix/quebrada.sh", "timeout_s": 20, "mutacoes": [
  {"id": "m", "arquivo": "fix/regras.txt", "regra": "a", "descricao": "qualquer", "procurar": "deny a", "trocar": "allow a"}]}
]}
J
ANTES=$(cat "$T/raiz/fix/regras.txt" | cksum)
"$PY" "$AQUI/mutar.py" --raiz "$T/raiz" --definicao "$T/def.json" --saida "$T/mut.json" >"$T/log" || falha "mutar.py saiu com erro"
[ "$ANTES" = "$(cat "$T/raiz/fix/regras.txt" | cksum)" ] || falha "a arvore de origem foi alterada"
"$PY" - "$T/mut.json" <<'P' || falha "resultado inesperado (ver acima)"
import json, sys
d = {b["nome"]: b for b in json.load(open(sys.argv[1]))["baterias"]}
r = {m["id"]: m["resultado"] for m in d["fix"]["mutacoes"]}
esperado = {"troca-a": "morta", "apaga-a": "morta", "troca-b": "sobrevivente", "so-comentario": "inaplicavel", "sumiu": "inaplicavel"}
assert r == esperado, r
f = d["fix"]
assert (f["total"], f["mortas"], f["sobreviventes"], f["inaplicaveis"], f["taxa_mortas"]) == (3, 2, 1, 2, 0.667), f
q = d["quebrada"]
assert q["base"] == "base-falha" and q["taxa_mortas"] is None and q["mutacoes"][0]["resultado"] == "nao-avaliada", q
print("OK: mutacao morta, sobrevivente, inaplicavel e base quebrada classificadas")
P
grep -q "SOBREVIVENTE troca-b" "$T/log" || falha "sobrevivente nao listada no relatorio"
# definicao baterias.json versionada: todo arquivo e trecho citado existe no repositorio
"$PY" - "$RAIZ" "$AQUI/baterias.json" <<'P' || falha "baterias.json cita arquivo inexistente"
import json, os, sys
raiz = sys.argv[1]; ids = set(); ruim = []
for b in json.load(open(sys.argv[2]))["baterias"]:
    for m in b["mutacoes"]:
        if (b["nome"], m["id"]) in ids: ruim.append(f"id repetido {m['id']}")
        ids.add((b["nome"], m["id"]))
        if not os.path.isfile(os.path.join(raiz, m["arquivo"])): ruim.append(f"{m['arquivo']} nao existe")
        if not m.get("apagar_linha") and "trocar" not in m: ruim.append(f"{m['id']} sem trocar")
assert not ruim, ruim
print("OK: baterias.json consistente")
P
echo "mutacao: ok"
