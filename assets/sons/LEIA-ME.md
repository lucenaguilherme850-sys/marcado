# Sons de verdade (opcional)

Hoje todos os sons do jogo são gerados por código (ver `scripts/sfx.gd`), então não há nenhuma licença para se preocupar.

Para trocar um som por uma gravação, coloque aqui um arquivo `.ogg`, `.wav` ou `.mp3` com um destes nomes. O jogo usa o arquivo no lugar do som gerado, sem mudar nenhum código:

| Nome do arquivo | O que é |
| --- | --- |
| `scream` | Grito do monstro quando alguém é marcado |
| `breath` | Respiração do monstro (em loop) |
| `skitter` | Estalos do monstro correndo |
| `heartbeat` | Batimento do coração (em loop) |
| `chase_loop` | Música de perseguição (em loop) |
| `drone` | Zumbido de fundo do prédio (em loop) |
| `step` | Passo de jogador |
| `creak` | Rangido distante |
| `knock` | Batidas numa porta |
| `drip` | Gota caindo |
| `slam` | Porta batendo |
| `whisper` | Sussurro |
| `pickup` | Fusível encaixando |

Sons em loop: no Godot, selecione o arquivo, aba Importar, marque "Loop" e clique em Reimportar.

**Licenças:** use só sons CC0 (domínio público) ou CC BY (precisa dar crédito). Nunca use CC BY-NC num jogo que vai ser vendido. Anote cada arquivo em `CREDITOS.md`, na raiz do projeto.

Boas fontes gratuitas: Freesound.org (filtre por licença CC0), Sonniss GDC Game Audio Bundle (sem royalties), Kenney.nl (CC0) e sua própria voz gravada e distorcida no Audacity.
