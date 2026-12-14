# Plano priorizado (sobre a v0.9.0)

Legenda: [R] precisa de resposta do usuário (ver `biblia/perguntas-abertas.md`).

## Fase 0: decidir (sem código)
1. [R] Fechar o final, o demônio e o pacto (voz e monstro já definidos) (personagens, nomes, contratante e vilão já estão decididos).
2. Registrar respostas em `biblia/`.

## Fase 1: enredo no que já existe (`scripts/lore.gd`)
3. Reescrever `lore.gd` sem a síndica Celina: bilhetes, pichações, ordem de serviço e finais para a lore da voz ao telefone.
3b. Ligar os 4 personagens aos andares e a objetos que mostrem a "vida antes".
4. Implementar as falas do vilão por telefones, rádios e interfones, em picos (poucas por andar), usando a vida de cada jogador.
4a. Estado "possuído" do monstro após o pacto no fim do 3º andar (`monster.gd`, `world.gd`, `sfx.gd`); testes em `tests/`.
4b. Escolha de personagem no menu (máx. 4 jogadores) e cena de abertura por jogador, todas com 40 s.
5. Desenhar o final forte e ajustar `END_*` e `ENDING_LINES`.

## Fase 2: ritmo e áudio (`scripts/sfx.gd`, `monster.gd`)
6. Criar um "diretor de ritmo": calma, tensão crescente e pico por andar, com intervalos de picos de áudio aleatórios.
7. Revisar a lista de sons contra o pilar "picos, não contínuo".

## Fase 3: jogabilidade sem poços de bug (`tasks.gd`, `floors.gd`, `tests/`)
8. Varredura de travas: tarefas, frestas, armários, elevador, portas; adicionar testes para cada uma.
9. Medir FPS por andar (modo leve incluído).

## Fase 4: cutscenes
10. [R] Escolher ferramentas grátis (proposta em `biblia/secundario-abertura-4-personagens.md`), gravar as 4 narrações (voz do Codex) e gerar os vídeos; depois encaixar em `cutscene.gd`.

## Fase 5: polimento
11. Modelos e sons finais, créditos (`CREDITOS.md`), teste com 4 a 6 jogadores.

Primeiro passo recomendado: Fase 0, itens 1 e 2.
