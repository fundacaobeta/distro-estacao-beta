#!/bin/sh
# Testes de ci/release/preparar.sh, sem rede. Cada caso monta um repositório git temporário.
set -eu
AQUI=$(cd "$(dirname "$0")" && pwd)
RAIZ=$(cd "$AQUI/../.." && pwd)
TMP=$(mktemp -d "${TMPDIR:-/tmp}/beta-release-teste.XXXXXX")
trap 'rm -rf "$TMP"' EXIT INT TERM
falhas=0
ok() { echo "ok   - $1"; }
falha() { echo "FALHA - $1" >&2; falhas=$((falhas + 1)); }

if sh -n "$AQUI/preparar.sh"; then ok "sintaxe preparar.sh"; else falha "sintaxe preparar.sh"; fi

# Cria um repositório mínimo e válido em $1
montar() {
  d=$1; mkdir -p "$d/docs" "$d/alicerce/agente" "$d/alicerce/extensao-navegador" "$d/config/nucleo"
  printf '0.1.0\n' > "$d/VERSION"
  printf '# Changelog\n\n## [0.1.0] - Não publicada\n' > "$d/CHANGELOG.md"
  printf '# Notas da versão 0.1.0\n' > "$d/docs/RELEASE-0.1.0.md"
  printf '[workspace.package]\nversion = "0.1.0"\n' > "$d/alicerce/agente/Cargo.toml"
  printf '{\n  "version": "0.1.0"\n}\n' > "$d/alicerce/extensao-navegador/manifest.json"
  printf '{\n  "version": "0.1.0"\n}\n' > "$d/alicerce/extensao-navegador/package.json"
  printf '1.0.0\n' > "$d/config/nucleo/VERSAO"
  ( cd "$d" && git init -q && git add -A && git -c user.name=t -c user.email=t@t -c commit.gpgsign=false commit -qm t )
}

rodar() { BETA_RELEASE_RAIZ=$1 sh "$AQUI/preparar.sh" --rapido; }

# 1. Caso válido: sai 0 e imprime a tag sem criá-la
D="$TMP/ok"; montar "$D"
if saida=$(rodar "$D" 2>&1); then
  ok "repositório consistente passa"
  case "$saida" in *"git tag -s v0.1.0"*) ok "imprime o comando de tag assinada" ;; *) falha "não imprimiu o comando de tag" ;; esac
  case "$saida" in *"1.0.0 (versão própria"*) ok "informa a versão do núcleo sem exigir igualdade" ;; *) falha "não informou o núcleo" ;; esac
  if [ -z "$(git -C "$D" tag)" ]; then ok "não criou tag"; else falha "criou tag"; fi
else
  falha "repositório consistente deveria passar: $saida"
fi

# 2. Árvore suja falha e não sugere tag
D="$TMP/sujo"; montar "$D"; echo x > "$D/novo"
if saida=$(rodar "$D" 2>&1); then falha "árvore suja deveria falhar"; else
  case "$saida" in *"git tag -s"*) falha "sugeriu tag com árvore suja" ;; *) ok "árvore suja falha sem sugerir tag" ;; esac
fi

# 3. Versão divergente em cada fonte
divergir() { # nome arquivo sed-expr
  D="$TMP/$1"; montar "$D"; sed "$3" "$D/$2" > "$D/$2.n" && mv "$D/$2.n" "$D/$2"
  ( cd "$D" && git add -A && git -c user.name=t -c user.email=t@t -c commit.gpgsign=false commit -qm d )
  if rodar "$D" >/dev/null 2>&1; then falha "divergência em $2 deveria falhar"; else ok "divergência em $2 falha"; fi
}
divergir cargo alicerce/agente/Cargo.toml 's/0\.1\.0/0.2.0/'
divergir manifest alicerce/extensao-navegador/manifest.json 's/0\.1\.0/0.2.0/'
divergir pkg alicerce/extensao-navegador/package.json 's/0\.1\.0/0.2.0/'
divergir changelog CHANGELOG.md 's/0\.1\.0/0.2.0/'
divergir notas docs/RELEASE-0.1.0.md 's/0\.1\.0/0.2.0/'

# 4. VERSION malformada e notas ausentes
D="$TMP/malformada"; montar "$D"; printf 'abc\n' > "$D/VERSION"; ( cd "$D" && git add -A && git -c user.name=t -c user.email=t@t -c commit.gpgsign=false commit -qm m )
if rodar "$D" >/dev/null 2>&1; then falha "VERSION malformada deveria falhar"; else ok "VERSION malformada falha"; fi
D="$TMP/semnotas"; montar "$D"; ( cd "$D" && git rm -q docs/RELEASE-0.1.0.md && git -c user.name=t -c user.email=t@t -c commit.gpgsign=false commit -qm n )
if rodar "$D" >/dev/null 2>&1; then falha "sem notas deveria falhar"; else ok "notas ausentes falham"; fi

# 5. O repositório real: versões dos componentes batem com VERSION, e o núcleo e os contratos não foram mexidos
V=$(tr -d ' \t\r\n' < "$RAIZ/VERSION")
if [ "$V" = "0.1.0" ]; then ok "VERSION real = 0.1.0"; else falha "VERSION real é $V"; fi
if [ "$(tr -d ' \t\r\n' < "$RAIZ/config/nucleo/VERSAO")" = "1.0.0" ]; then ok "config/nucleo/VERSAO continua 1.0.0"; else falha "config/nucleo/VERSAO mudou"; fi
if [ -f "$RAIZ/alicerce/agente/contrato/beta.telemetria.v1.schema.json" ]; then ok "contrato beta.telemetria/v1 presente"; else falha "contrato de telemetria ausente"; fi
# Nas conferências de arquivos (sem exigir árvore limpa), o repositório real passa
saida=$(BETA_RELEASE_RAIZ="$RAIZ" sh "$AQUI/preparar.sh" --rapido 2>&1 || true)
case "$saida" in
  *"FALHA - CHANGELOG"*|*"FALHA - docs/RELEASE"*|*"FALHA - alicerce"*|*"FALHA - apps"*) falha "versões do repositório real não batem: $saida" ;;
  *) ok "VERSION, CHANGELOG, notas e componentes do repositório real batem" ;;
esac

[ "$falhas" -eq 0 ] || { echo "$falhas falha(s)" >&2; exit 1; }
echo "ci/release: todos os testes passaram"
