# Plano priorizado (sobre a v0.9.0)

Legenda: [R] precisa de resposta do usuário (ver `biblia/perguntas-abertas.md`).

## Fase 0: decidir (sem código)
1. [R] Fechar personagem 3, vilão (motivo) e final. Nada de roteiro novo antes disso.
2. Registrar respostas em `biblia/`.

## Fase 1: enredo no que já existe (`scripts/lore.gd`)
3. Ligar os personagens às notas: um bilhete/objeto por andar que mostre a "vida antes" de cada um.
4. Reescrever o vilão para provocar as vidas dos jogadores (falas em picos, não o tempo todo).
5. Desenhar o final forte e ajustar `END_*` e `ENDING_LINES`.

## Fase 2: ritmo e áudio (`scripts/sfx.gd`, `monster.gd`)
6. Criar um "diretor de ritmo": calma, tensão crescente e pico por andar, com intervalos de picos de áudio aleatórios.
7. Revisar a lista de sons contra o pilar "picos, não contínuo".

## Fase 3: jogabilidade sem poços de bug (`tasks.gd`, `floors.gd`, `tests/`)
8. Varredura de travas: tarefas, frestas, armários, elevador, portas; adicionar testes para cada uma.
9. Medir FPS por andar (modo leve incluído).

## Fase 4: cutscenes
10. [R] Lista de cenas e roteiro de prompts para vídeo de IA; ponto de encaixe em `cutscene.gd`.

## Fase 5: polimento
11. Modelos e sons finais, créditos (`CREDITOS.md`), teste com 4 a 6 jogadores.

Primeiro passo recomendado: Fase 0, itens 1 e 2.
