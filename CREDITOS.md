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

## Texturas (assets/texturas/bib, copiadas da Biblioteca 3D do PC por tools/import_biblioteca.gd)
- [ambientCG](https://ambientcg.com) — CC0 (domínio público): PaintedPlaster017 (reboco), Concrete048 (concreto),
  Terrazzo013 (granilite), PavingStones152 (calçada), Road012A (asfalto), Metal064 (metal), Carpet016 (carpete).
- Imagens do jogo (parede creme, barra verde, papel de parede, piso de cerâmica, taco, granilite da portaria,
  pastilha de fachada, azulejo, foto da rua, quadro de avisos, foto de família, placa de saída): geradas na conta
  do dono do projeto.

## Modelos da Biblioteca 3D (assets/modelos)
- tv, radio, telefone, cadeira_rodas, comoda, armario_ferro, planta, lixeira, criado_mudo: da pasta Biblioteca 3D
  do PC (Poly Haven / ambientCG, CC0, ou gerados no Hyper3D do dono — ver LEIA-ME da Biblioteca).
- cama_eletrica, quadro_fusiveis, fusivel: gerados no Hyper3D (14/12/2026).
