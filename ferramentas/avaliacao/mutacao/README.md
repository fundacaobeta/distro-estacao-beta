# Teste de mutação das travas (R4, CA4)

Mede se as baterias de segurança notam quando uma trava é enfraquecida. Para cada mutação, `mutar.py` copia as pastas da bateria para um diretório temporário, muda um trecho, roda a bateria e registra o resultado. O repositório real não é alterado.

| Resultado | Significado |
|---|---|
| `morta` | a bateria falhou: a trava tem teste |
| `sobrevivente` | a bateria passou: nada testa aquela trava (achado) |
| `inaplicavel` | o trecho não existe mais (ajustar `baterias.json`) |
| `nao-avaliada` | a bateria já falha sem mutação; nada é medido |

- `baterias.json`: baterias e mutações (texto literal, primeira ocorrência fora de comentário). Baterias: `politicas-estatico`, `rede-nftables`, `eventos-estatico`, `config-travas`.
- `avaliar.sh`: roda tudo, grava `../saida/mutacao.json` e só avisa. `MUTACAO_AMOSTRA=N` limita as mutações por bateria. Leva cerca de 1 a 2 minutos (4 execuções em paralelo; `config-travas` amostra 5 mutações).
- `testar.sh`: prova o mecanismo com uma bateria de fixture (uma mutação morre, outra sobrevive).
- Todas as baterias rodam sem Docker (`BETA_COM_DOCKER` é removida). Mutações que só uma bateria em contêiner pega aparecem como sobreviventes aqui; isso é o que a parte estática não cobre.
- Para acrescentar uma mutação, copie uma entrada de `baterias.json`. Não edite as baterias para matar sobreviventes sem decisão do dono.
