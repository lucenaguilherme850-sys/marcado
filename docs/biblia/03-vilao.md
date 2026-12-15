# Vilão (PRINCIPAL) - definido pelo Codex, detalhado pelo Claude

**[DECIDIDO pelo Codex]** O vilão é alguém que quer mais pessoas para sacrificar num ritual. No decorrer do jogo, em certo ponto, ele toma alguma coisa ou fecha um pacto com um demônio, fica possuído e passa a perseguir os jogadores ainda mais. Contratante = a voz ao telefone (opção B).
Abaixo, o que é **[PROPOSTA do Claude]** para revisão.

## Quem era [PROPOSTA]
**Otávio, zelador do Edifício Santa Luzia** (nome já existente no código/lore). Cultista: queria trazer de volta a **filha**, que morreu no prédio, por meio de um ritual **[DECIDIDO pelo Codex: a filha, não a esposa]**. Para isso se trancou no quartinho atrás do elevador, que ele mesmo mandou emparedar ("para ele não descer"). Hoje é chamado de **o Inquilino**. Ele não é vítima de ninguém: está preso pelo ritual que começou.
**Mantido** do código/lore atual: Otávio, quartinho atrás do elevador, parede nova, escada lacrada, a lista de eletricistas (3, 4, 5, 4 pessoas em 1998, 2003, 2011, 2019), a marca e o armário de risquinhos.
**Trocado:** a síndica Celina sai; Otávio deixa de ser "só um sozinho que quer ser visto" e passa a ser o sacrificador. "Ele só quer ser visto" vira a mentira que ele conta.

## O demônio [DECIDIDO pelo Codex]
Sem nome: **"o Senhorio"**, dono do apartamento 000. Aparece só por pareidolia (formas sugeridas em sombras, manchas e paredes; nunca mostrado por inteiro).

## O ritual [DECIDIDO pelo Codex: pacto no fim do 3º andar e ritual de 4 pessoas]
Precisa de **4 pessoas** (um para cada ponto do ritual; combina com o mínimo e o máximo de 4 jogadores). Já tentou antes (1998, 2003, 2011 e 2019): **cada tentativa falha custou 4 vidas** e nunca completou. Precisa de **eletricistas** porque o ritual usa a energia do prédio: o circuito dos fusíveis, disjuntores e relés é o altar. Os jogadores, ao ligar o prédio, **estão ajudando o ritual sem saber**. Escolhe gente que ninguém procura para que ninguém investigue.

## A isca e a voz [PROPOSTA]
Envelope com dinheiro adiantado e endereço, sem assinatura. Ao telefone, a voz de Otávio sabe da vida de cada um (as cenas de abertura). O dinheiro é a isca; o adiantamento prende. Depois ele fala por telefones, rádios e interfones do prédio, em picos: usa a vida de cada jogador para dizer "não adianta correr, já estão mortos por dentro".

## As duas fases (pacto no fim do 3º andar decidido; detalhes da fase 2 são PROPOSTA)
**Fase 1, antes do pacto (1º ao 3º andar):** Otávio ainda é só a voz e o monstro da parede (mecânica atual). Provoca pouco, com voz humana, calma, quase amigável ("fiquem, eu pago mais"). O monstro é o "servo" dele: gruda, marca, passa a marca.
**O pacto, no fim do 3º andar:** quando os 3 fusíveis-mestres ligam e a "parede nova" cede, o circuito do ritual fecha. Otávio bebe a tintura/assina com sangue e **fecha o pacto com o demônio**. Cena curta (som e pareidolia, sem mostrar demais): luzes caem, o elevador sobe sozinho, a voz muda.
**Fase 2, depois do pacto (4º ao 6º andar):** possuído, ele mesmo vira o caçador.
- Mais rápido e mais agressivo, mas ainda abaixo do sprint do jogador (regra atual: teto 5,1 contra 5,6 do sprint; manter para não criar mortes injustas).
- Espera menos depois do grito, perde o rastro mais devagar, ouve de mais longe.
- Provocações mais pessoais e mais frequentes, com a voz do demônio misturada à de Otávio; fala o nome do jogador marcado.
- Áudio: voz mais grave, respiração dupla, sussurros mesmo sem ele por perto; música de perseguição mais agressiva. Mantém a regra "picos, não o tempo todo".
- Visual: olhos vermelhos, rosto mais deformado, luzes enlouquecem mais.
- Objetivo do ritual: levar os 4 até o último andar; escapar = recusar o sacrifício (ver final em aberto).

## Como encaixa no código atual (nada alterado agora)
- `monster.gd`: já tem `rage` (0 a 1), que sobe a cada item achado, `_floor_factor` (andares) e `CHASE_SPEED_CAP`. Hoje `_floor()` não passa de 2. Sugestão futura: um estado `possuido` ligado ao andar (>=4), que soma ao `rage`, reduz a espera pós-grito (1,6 s), amplia a audição e troca o rig/sons. Tudo reaproveita o que já existe.
- `world.gd`: `monster.enrage(found / fuse_count)` já aumenta a raiva por item; o pacto seria um novo evento ao concluir o 3º andar (onde hoje `monster.vanish()` é chamado).
- `lore.gd`: reescrever bilhetes, pichações e finais (sem Celina); `cutscene.gd`: cena do pacto e vozes por telefone.
- `sfx.gd`: falas do vilão em picos e voz possuída.
- `rig`: variante possuída do monstro (olhos vermelhos).
