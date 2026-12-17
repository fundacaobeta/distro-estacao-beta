#!/bin/sh
# Testes do firewall da estacao. Padrao: estatico (sem rede, sem Docker).
# BETA_COM_DOCKER=1 roda tambem testes/rodar-docker.sh (dois conteineres, nft real, ~440 MB de imagem).
set -eu
AQUI=$(cd "$(dirname "$0")" && pwd)
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
falha() { echo "FALHA: $*" >&2; exit 1; }
# 1. Renderiza as 3 edicoes; nenhum marcador sobra; conjuntos e cadeias existem.
for e in lite comum escolar; do
  sh "$AQUI/renderizar.sh" --edicao "$e" --vars "$AQUI/exemplo.env" --saida "$T/$e" >/dev/null
  grep -q '@@' "$T/$e/beta.nft" && falha "marcador sobrou em $e"
  for c in 'set dns4' 'set doh4' 'chain entrada' 'chain saida' 'th dport { 53, 853 }' 'policy drop;'; do
    grep -q "$c" "$T/$e/beta.nft" || falha "$e sem '$c'"
  done
  grep -q '10.20.0.53' "$T/$e/beta.nft" || falha "$e sem o resolvedor do tenant"
  grep -q 'beta-nft:dns-externo' "$T/$e/beta.nft" || falha "$e sem log de DNS externo"
  grep -q '^add element inet beta doh4' "$T/$e/doh-sets.nft" || falha "$e sem doh4"
done
grep -q 'policy accept' "$T/comum/beta.nft" || falha "comum deveria aceitar a saida"
grep -q 'policy accept' "$T/lite/beta.nft" || falha "lite deveria aceitar a saida"
grep -q 'chain saida' "$T/escolar/beta.nft" && grep -A1 'chain saida' "$T/escolar/beta.nft" | grep -q 'policy drop' || falha "escolar deveria negar a saida por padrao"
# 1b. Invariantes de seguranca (DNS externo, DoH, VPN, SSH, pacote invalido, gestao), avaliados sobre o render.
python3 "$AQUI/testes/validar_estatico.py" "$AQUI" > "$T/invariantes.txt" || { grep -v '^OK' "$T/invariantes.txt" >&2; falha "invariantes do firewall"; }
# 2. Determinismo (mesma entrada, mesmos bytes).
sh "$AQUI/renderizar.sh" --edicao comum --vars "$AQUI/exemplo.env" --saida "$T/c2" >/dev/null
cmp -s "$T/comum/beta.nft" "$T/c2/beta.nft" && cmp -s "$T/comum/doh-sets.nft" "$T/c2/doh-sets.nft" || falha "saida nao deterministica"
# 3. Entrada invalida e rejeitada (sem injetar regra pela variavel).
printf 'BETA_DNS_RESOLVEDORES_V4="10.0.0.1; flush ruleset"\n' > "$T/mau.env"
sh "$AQUI/renderizar.sh" --edicao comum --vars "$T/mau.env" --saida "$T/m" >/dev/null 2>&1 && falha "variavel com injecao aceita"
printf 'BETA_DNS_RESOLVEDORES_V4=""\n' > "$T/vazio.env"
sh "$AQUI/renderizar.sh" --edicao comum --vars "$T/vazio.env" --saida "$T/m" >/dev/null 2>&1 && falha "sem resolvedor deveria falhar"
sh "$AQUI/renderizar.sh" --edicao xyz --vars "$AQUI/exemplo.env" --saida "$T/m" >/dev/null 2>&1 && falha "edicao invalida aceita"
# 4. Semente: so enderecos validos; arquivos de lista nao trazem dado privado.
for f in doh-semente-ipv4.txt doh-semente-ipv6.txt; do
  grep -q 'Origem:' "$AQUI/$f" && grep -q '2026-' "$AQUI/$f" || falha "$f sem origem e data"
done
grep -v '^#' "$AQUI/doh-semente-ipv4.txt" | grep -v -E '^([0-9]{1,3}\.){3}[0-9]{1,3}$' && falha "semente IPv4 com linha invalida"
grep -E '^(10\.|192\.168\.|127\.)' "$AQUI/doh-semente-ipv4.txt" && falha "semente com endereco privado"
# 5. Unidades systemd, se o verificador existir.
if command -v systemd-analyze >/dev/null 2>&1; then
  systemd-analyze verify "$AQUI/systemd/beta-nftables.service" 2>&1 | grep -v -E 'nft|nftables|/usr/(sbin|libexec)' | grep -E 'error|Failed' && falha "unit invalida" || true
fi
# 6. Sintaxe pelo proprio nft, se existir (no Mac nao existe: roda no Docker).
if command -v nft >/dev/null 2>&1 && printf 'table inet t {}\n' | nft -c -f - >/dev/null 2>&1; then
  for e in lite comum escolar; do nft -c -f "$T/$e/beta.nft" || falha "nft -c em $e"; done
else echo "nft ausente ou sem permissao: sintaxe so no teste com Docker"; fi
echo "rede: estatico ok"
[ "${BETA_COM_DOCKER:-0}" = 1 ] || { echo "rede: testes em conteiner pulados (BETA_COM_DOCKER=1)"; exit 0; }
sh "$AQUI/testes/rodar-docker.sh"
