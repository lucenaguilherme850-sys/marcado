# Modelos 3D (Hyper3D Rodin Gen-2.5)

Gerados em 13/12/2026. Texturas reduzidas para 1024 px no Blender para o repositório ficar leve
(os originais em 2K ficaram em `Documentos/hyper3d_originais` no PC).

| Arquivo | O que é | Onde aparece |
|---|---|---|
| monstro.glb | Marcado: pálido, magro, braços e dedos compridos, olhos claros. Com esqueleto e 3 animações: `human_000071` (parado), `human_000187` (andar de monstro), `human_000118` (corrida) | `scripts/monster_rig.gd` |
| sofa.glb, mesa.glb, estante.glb, caixas.glb, cama.glb | Móveis dos apartamentos | `world.gd` → `_make_prop` |
| armario.glb | Armário de esconder (portas de veneziana) | `world.gd` → `_make_closet` |
| elevador.glb | Portas de aço do elevador de carga | `world.gd` → `_build_elevator` |

Se um arquivo for apagado, o jogo volta a usar a peça feita por código (`scripts/modelos.gd`).
