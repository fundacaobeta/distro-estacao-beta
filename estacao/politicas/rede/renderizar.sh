#!/bin/sh
# Renderiza o firewall da estacao: modelo + variaveis do tenant + edicao -> arquivos .nft.
# Uso: renderizar.sh --edicao lite|comum|escolar [--perfil ID] --vars ARQUIVO.env --saida DIR
# Saida restrita (lista de permissao, so web e impressao): so na edicao Escolar E para perfil de aluno
# (D24). `escola-professor` e `escola-secretaria` usam a saida padrao (a mesma da Comum), assim como
# o filtro de DNS padrao. Sem --perfil na edicao Escolar vale o perfil de aluno (falha fechada).
# Saida: DIR/beta.nft (tabela) e DIR/doh-sets.nft (conjuntos DoH, a partir da semente).
# POSIX sh. Saida deterministica. Variaveis (listas separadas por espaco):
#   BETA_DNS_RESOLVEDORES_V4  obrigatoria (nao ha firewall de DNS sem resolvedor)
#   BETA_DNS_RESOLVEDORES_V6, BETA_REDE_INTERNA (padrao RFC 1918), BETA_GESTAO_V4, BETA_REDE_TI_SSH
set -eu
AQUI=$(cd "$(dirname "$0")" && pwd)
EDICAO= VARS= SAIDA= PERFIL=
while [ $# -gt 0 ]; do
  case $1 in
    --edicao) EDICAO=$2; shift 2 ;;
    --perfil) PERFIL=$2; shift 2 ;;
    --vars) VARS=$2; shift 2 ;;
    --saida) SAIDA=$2; shift 2 ;;
    *) echo "opcao desconhecida: $1" >&2; exit 2 ;;
  esac
done
case $EDICAO in lite|comum|escolar) ;; *) echo "edicao invalida: '$EDICAO'" >&2; exit 2 ;; esac
case $PERFIL in *[!a-z0-9-]*) echo "perfil invalido: '$PERFIL'" >&2; exit 2 ;; esac
[ -n "$VARS" ] && [ -n "$SAIDA" ] || { echo "faltam --vars e --saida" >&2; exit 2; }
# O ambiente vence o arquivo, como no instalar.sh.
for v in BETA_DNS_RESOLVEDORES_V4 BETA_DNS_RESOLVEDORES_V6 BETA_REDE_INTERNA BETA_GESTAO_V4 BETA_REDE_TI_SSH; do
  eval "amb_$v=\${$v-__nao_definida__}"
done
# shellcheck disable=SC1090
. "$VARS"
for v in BETA_DNS_RESOLVEDORES_V4 BETA_DNS_RESOLVEDORES_V6 BETA_REDE_INTERNA BETA_GESTAO_V4 BETA_REDE_TI_SSH; do
  eval "a=\$amb_$v"
  [ "$a" = "__nao_definida__" ] || eval "$v=\$a"
done
: "${BETA_DNS_RESOLVEDORES_V4:?defina BETA_DNS_RESOLVEDORES_V4}"
BETA_DNS_RESOLVEDORES_V6=${BETA_DNS_RESOLVEDORES_V6-}
BETA_REDE_INTERNA=${BETA_REDE_INTERNA-10.0.0.0/8 172.16.0.0/12 192.168.0.0/16}
BETA_GESTAO_V4=${BETA_GESTAO_V4-}
BETA_REDE_TI_SSH=${BETA_REDE_TI_SSH-}

# Valida cada item: so digitos, hex, ponto, dois-pontos e barra. Evita injetar regra do nft pela variavel.
valida() { # nome lista
  for item in $2; do
    case $item in
      *[!0-9a-fA-F.:/]*|"") echo "valor invalido em $1: '$item'" >&2; exit 2 ;;
    esac
  done
}
valida BETA_DNS_RESOLVEDORES_V4 "$BETA_DNS_RESOLVEDORES_V4"
valida BETA_DNS_RESOLVEDORES_V6 "$BETA_DNS_RESOLVEDORES_V6"
valida BETA_REDE_INTERNA "$BETA_REDE_INTERNA"
valida BETA_GESTAO_V4 "$BETA_GESTAO_V4"
valida BETA_REDE_TI_SSH "$BETA_REDE_TI_SSH"

elem() { # lista -> "elements = { a, b }" ou vazio
  [ -n "$1" ] || return 0
  printf 'elements = { %s }' "$(printf '%s' "$1" | tr -s ' ' | sed 's/^ //; s/ $//; s/ /, /g')"
}
mkdir -p "$SAIDA"
# D24: a saida restrita vale so para aluno. Professor e secretaria ficam como a Comum.
RESTRITA=0
if [ "$EDICAO" = escolar ]; then
  case $PERFIL in escola-professor|escola-secretaria) RESTRITA=0 ;; *) RESTRITA=1 ;; esac
fi
if [ "$RESTRITA" = 1 ]; then POL=drop; ATIVA='#@escolar '; INATIVA='#@aberta '; else POL=accept; ATIVA='#@aberta '; INATIVA='#@escolar '; fi
sed -e "s|@@ELEM_DNS4@@|$(elem "$BETA_DNS_RESOLVEDORES_V4")|" \
    -e "s|@@ELEM_DNS6@@|$(elem "$BETA_DNS_RESOLVEDORES_V6")|" \
    -e "s|@@ELEM_INTERNA4@@|$(elem "$BETA_REDE_INTERNA")|" \
    -e "s|@@ELEM_GESTAO4@@|$(elem "$BETA_GESTAO_V4")|" \
    -e "s|@@ELEM_TISSH4@@|$(elem "$BETA_REDE_TI_SSH")|" \
    -e "s|@@POLITICA_SAIDA@@|$POL|" \
    "$AQUI/nftables/beta.nft.modelo" |
  grep -v "^$INATIVA" | sed "s|^$ATIVA||" > "$SAIDA/beta.corpo.tmp"
{ echo "# GERADO por renderizar.sh (edicao $EDICAO, perfil ${PERFIL:-nao informado}, saida $([ "$RESTRITA" = 1 ] && echo restrita || echo padrao)). Nao edite: a fonte e nftables/beta.nft.modelo."
  cat "$SAIDA/beta.corpo.tmp"; } > "$SAIDA/beta.nft"
rm -f "$SAIDA/beta.corpo.tmp"
# Os campos de rede interna aceitam so IPv4 (interna4, gestao4, ti_ssh4): rejeita IPv6 neles.
for v in "$BETA_DNS_RESOLVEDORES_V4" "$BETA_REDE_INTERNA" "$BETA_GESTAO_V4" "$BETA_REDE_TI_SSH"; do
  case $v in *:*) echo "endereco IPv6 em variavel so IPv4: $v" >&2; exit 2 ;; esac
done
# Conjuntos DoH: da semente versionada. atualizar-doh.sh troca por uma lista maior.
"$AQUI/atualizar-doh.sh" --semente --saida "$SAIDA/doh-sets.nft" --excluir "$BETA_DNS_RESOLVEDORES_V4 $BETA_DNS_RESOLVEDORES_V6"
echo "renderizado: $SAIDA/beta.nft $SAIDA/doh-sets.nft"
