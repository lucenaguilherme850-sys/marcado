# Estado do código, v0.9.0 (SECUNDÁRIO)
Branch `claude/integracao-revisao`. Godot 4.7, ~8,8 mil linhas em `scripts/`.
- `floors.gd` (6 andares, gerado por `tools/make_floors.gd`), `tasks.gd` (tarefas por andar), `monster.gd`/`monster_rig.gd` (IA e visual), `player.gd`/`person_rig.gd`, `network.gd` (co-op por IP, porta 7777), `lore.gd` (bilhetes, pichações, cenas, finais), `cutscene.gd` (texto sobre preto, pulável), `sfx.gd`, `details.gd`/`exterior.gd`/`world.gd` (cenário), `hud.gd`, `settings*.gd`.
- Testes em `tests/` (smoke, skip, tasks, floors, cutscene, devour, outlast, settings).
- Mecânicas: fusíveis, armários, luz roxa, rato + cama elétrica, frestas, barulho atrai o monstro, elevador real, F9 pula andar (teste).
- História atual: 13 bilhetes, 3 finais (win / bad / lose).
