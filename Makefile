# Monorepo Estação Beta + BETA Alicerce.
# Os alvos chamam ci/testar.sh <area>, que roda os testar.sh de cada área. O CI (GitHub Actions ou Forgejo)
# chama os mesmos alvos, só para as áreas alteradas (ci/areas-alteradas.sh).

AREAS := docs config ferramentas estacao alicerce lab pesquisa

.PHONY: help test validar docs $(addprefix test-,$(AREAS)) areas-alteradas

help:
	@echo "make test           roda os testes de todas as areas"
	@echo "make test-<area>    roda os testes de uma area ($(AREAS))"
	@echo "make validar        valida docs (specs, ADRs, links)"
	@echo "make areas-alteradas BASE=<ref>  lista areas alteradas desde BASE"

test: $(addprefix test-,$(AREAS))

$(addprefix test-,$(AREAS)): test-%:
	@sh ci/testar.sh $*

validar docs:
	@python3 ferramentas/docs/validar.py

areas-alteradas:
	@sh ci/areas-alteradas.sh $(BASE)
