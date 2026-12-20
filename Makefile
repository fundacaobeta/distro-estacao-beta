# Monorepo Estação Beta + BETA Alicerce.
# Os alvos chamam ci/testar.sh <area>, que roda os testar.sh de cada área. O CI (GitHub Actions ou Forgejo)
# chama os mesmos alvos, só para as áreas alteradas (ci/areas-alteradas.sh).

AREAS := docs config ferramentas estacao alicerce lab pesquisa apps ci

.PHONY: help test zerar-pulados validar docs $(addprefix test-,$(AREAS)) areas-alteradas avaliar placar

help:
	@echo "make test           roda os testes de todas as areas"
	@echo "make test-<area>    roda os testes de uma area ($(AREAS))"
	@echo "make validar        valida docs (specs, ADRs, links)"
	@echo "make areas-alteradas BASE=<ref>  lista areas alteradas desde BASE"
	@echo "make avaliar        roda as avaliacoes de qualidade (ferramentas/avaliacao/*/avaliar.sh), sem rede"
	@echo "make placar         gera docs/PLACAR.md a partir dos resultados"

# `make test` zera a contagem de pulados (ferramentas/avaliacao/saida/pulados.json) antes de rodar as areas.
test: zerar-pulados $(addprefix test-,$(AREAS))

zerar-pulados:
	@python3 ferramentas/avaliacao/regras/pulados.py --zerar

$(addprefix test-,$(AREAS)): test-%:
	@sh ci/testar.sh $*

validar docs:
	@python3 ferramentas/docs/validar.py

areas-alteradas:
	@sh ci/areas-alteradas.sh $(BASE)

# Avaliacoes de qualidade (spec laboratorio/avaliacao-de-qualidade). Roda todas e falha se alguma bloquear.
# PULAR="mutacao" salta modulos (a mutacao leva ~1,5 min; o CI por push a salta).
PULAR ?=
avaliar:
	@rc=0; for s in ferramentas/avaliacao/*/avaliar.sh; do \
	  [ -f "$$s" ] || continue; \
	  case " $(PULAR) " in *" $$(basename $$(dirname $$s)) "*) echo "==> avaliar: $$s (pulado por PULAR)"; continue;; esac; \
	  echo "==> avaliar: $$s"; sh "$$s" || rc=1; \
	done; exit $$rc

# O gerador do placar fica em ferramentas/avaliacao/placar/gerar.sh (outra frente).
placar:
	@if [ -f ferramentas/avaliacao/placar/gerar.sh ]; then sh ferramentas/avaliacao/placar/gerar.sh; \
	else echo "placar: ferramentas/avaliacao/placar/gerar.sh ainda nao existe"; fi
