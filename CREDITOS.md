# Créditos

## Código e arte
Marcado — projeto original (história, mapas, código e cenas).
- Cenário, eletricistas (jogadores), portas animadas, escada de tijolos, pichações e cartazes: feitos por código no Godot (`scripts/world.gd`, `scripts/person_rig.gd`).
- Os mapas dos andares 2 e 3 são gerados por `tools/make_floors.py`.
- Monstro, móveis, armário, portas, elevador e luminárias em `assets/modelos/`: gerados com Hyper3D Rodin (veja `assets/modelos/LEIA-ME.md`), texturas reduzidas no Blender. Gerados para este projeto, sem material de terceiros.

## Sons
Todos os sons atuais são **gerados por código** (`scripts/sfx.gd`): grito, respiração, estalos, coração, música de perseguição, zumbido, passos, rangidos, batidas, gotas, porta, sussurro, telefone, motor de elevador e "ding". Não usam nenhum arquivo de terceiros.

Ao adicionar um som em `assets/sons/`, anote aqui:

| Arquivo | Autor | Fonte (link) | Licença |
| --- | --- | --- | --- |
| (nenhum ainda) | | | |

## Motor
[Godot Engine](https://godotengine.org) — licença MIT.
