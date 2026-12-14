# CLAUDE.md: Marcado

Terror cooperativo em primeira pessoa, **Godot 4.7**, **até 4 jogadores** (rede por IP, porta 7777). Cenário: Edifício Santa Luzia, 6 andares. Versão atual do código: 0.9.0 (branch `claude/integracao-revisao`). Responda e escreva em português do Brasil.

## Onde está a verdade
- Bíblia do jogo: `docs/biblia/` (arquivos "principal" valem sempre; "secundario-*" só quando a tarefa pedir).
- Decisões: `docs/biblia/decisoes.md`. Perguntas abertas: `docs/biblia/perguntas-abertas.md`.
- Plano priorizado: `docs/plano.md`. Análise do bloco de notas original: `docs/analise-do-bloco-de-notas.md`.
- Não copie a bíblia aqui; leia os arquivos. Se uma decisão mudar, atualize `decisoes.md` e o arquivo da bíblia.

## Decidido (resumo)
- **Pilares:** empatia com personagens e ambiente (o mais importante); vilão com motivo que provoca a vida dos jogadores; áudio em picos espaçados, nunca contínuo; ritmo lento na tensão e clímax que quebra o padrão; pareidolia (não descrever demais); final forte; imersão sensorial.
- **Personagens (cada jogador escolhe um, máx. 4):** Everaldo (eletricista viúvo), Rodrigo (ex-rico), Cláudio (pedreiro-marreteiro), Wilson (ex-vigilante). Os dois primeiros são do bloco do Codex; os outros e os nomes foram propostos e aprovados.
- **Contratante (opção B):** envelope com dinheiro adiantado e endereço, e uma voz ao telefone que sabe da vida de cada um. A voz é o próprio vilão. Dona Celina foi descartada.
- **Vilão:** quer mais pessoas para sacrificar num ritual. Em certo ponto fecha pacto com um demônio, fica possuído e persegue mais. Proposta do Claude em revisão: Otávio, zelador emparedado; ritual de 4 pessoas; pacto no fim do 3º andar; fase 1 = andares 1 a 3, fase 2 = andares 4 a 6 (monstro mais agressivo, provocações pessoais, áudio mais pesado, sempre abaixo do sprint do jogador).
- **Abertura:** 4 cutscenes de vídeo, uma por personagem, narradas em 1ª pessoa em português (voz masculina, gravada pelo Codex), **40 s cada**, todas terminando na fachada do prédio às 23h40. O jogador entra assim que a sua acaba.
- **Técnico:** FPS fluido (há modo leve em placas simples); tarefas e puzzles sempre com solução, sem poços de bug que prendam o jogador; monstro nunca passa do sprint (teto 5,1 contra 5,6 m/s).

## Código (v0.9.0)
- `scripts/`: `world.gd` (mapa, luzes, fusíveis, andares), `floors.gd` (mapas gerados por `tools/make_floors.gd`), `tasks.gd` (tarefas por andar), `monster.gd`/`monster_rig.gd` (IA e visual; `rage`, `_floor_factor`, teto de velocidade), `player.gd`/`person_rig.gd`, `network.gd`, `main.gd`, `hud.gd`, `lore.gd` (bilhetes, pichações, cenas e finais), `cutscene.gd`, `sfx.gd` (sons por código), `details.gd`/`exterior.gd`, `settings*.gd`.
- `tests/`: smoke, skip, tasks, floors, cutscene, devour, outlast, settings. `tools/`: geradores e capturas. Detalhes de mecânicas no `README.md`.
- Observação: `lore.gd` ainda cita a síndica Celina (lore antiga); será reescrito, mas só quando pedirem.

## Como rodar e testar (Godot 4.7.2 ou mais novo)
- Jogar: abra a pasta no Godot e aperte F5. Modo teste (sozinho): marque "Modo teste" antes de hospedar. Outra porta: `MARCADO_PORTA=7799`.
- Testes: `godot --path . -s res://tests/smoke_test.gd`; `godot --headless --path . -s res://tests/settings_test.gd`; demais testes em `tests/` do mesmo jeito.
- Rede: `godot --headless --path . -- --host --name=Ana --autostart --quit-after=9` e `-- --join=127.0.0.1 --name=Bia --quit-after=8`.
- Antes de propor mudança no código, rode o teste da área afetada; reroda só o que falhou.

## Regras de trabalho
1. Consulte o agente `guardiao-do-jogo` (`.claude/agents/`) para fatos do jogo e o `planejador` para decidir a ordem do trabalho, só quando a tarefa pedir. Ele devolve só o necessário.
2. **Não invente** o que está marcado como aberto ou proposta; pergunte ao usuário e registre a resposta em `decisoes.md`.
3. **Não mexa em código do jogo sem pedido explícito.** Tarefas de docs ficam em `docs/`.
4. Mantenha pilares: áudio em picos, ritmo, pareidolia, FPS e ausência de travas.
5. Branch de trabalho: a indicada pela tarefa; PR com descrição em português.

## Ainda em aberto
- Final forte: como é, e se os 3 finais atuais (win/bad/lose) continuam.
- Demônio (nome/aparência), o que Otávio queria recuperar e se pacto e ritual de 4 estão aprovados.
- Ferramentas grátis para gerar os vídeos (a sugestão Veo 3 + Hailuo + Speechma + DaVinci não foi aprovada).
- Como mostrar a "vida boa antes" dentro do jogo; quantidade de picos de áudio e falas do vilão por andar.
- Reescrever bilhetes, pichações e finais sem a síndica; nomes e histórias dos 4 ainda podem mudar.
- Lista completa: `docs/biblia/perguntas-abertas.md`.
