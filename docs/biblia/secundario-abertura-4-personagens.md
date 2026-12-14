# Abertura: 4 personagens e 4 cutscenes (PROPOSTA, aguarda decisão do Codex)

Tudo aqui é **proposta do Claude**, exceto onde marcado **[DO BLOCO]**. Nada foi decidido ainda.

## 1. Fio comum (proposta)
- **Quem contrata:** Dona Celina, a síndica (já existe no `lore.gd`). Ela escolhe "gente que ninguém procura": cada um dos 4 está sozinho, endividado ou de luto. Isso liga a empatia dos personagens ao vilão e à frase "gente que ninguém procura" da página do diário.
- **O trabalho:** "religar a energia e consertar o elevador de carga do Edifício Santa Luzia" (igual ao jogo atual).
- **Por que paga tanto e adiantado:** o adiantamento chega na hora certa para cada um e é a chance de recuperar o que perderam. Quem chega nunca pergunta por que paga tanto, porque precisa. O adiantado também é o que prende: já gastaram.
- **Como cada um recebe a oferta:** cartão/ordem de serviço com a mesma frase: "Pagamento em dinheiro, na hora. Tratar com Dona Celina." Cada um chega por um caminho diferente (indicação, anúncio, mensagem), sempre no pior momento.
- **Vilão:** o Inquilino provoca depois com a vida de cada um (ver `03-vilao.md`). As cenas plantam os detalhes que ele vai usar (o cachorro, a festa, etc.).

## 2. Os 4 personagens (nomes de trabalho, propostas)
| # | Personagem | Origem | Perda | Papel no co-op (andares atuais) |
|---|---|---|---|---|
| 1 | **Eletricista viúvo** [DO BLOCO] | Concurso, boa vida, 2 filhos, 1 cachorro | Esposa morre, bebe, filhos vão para a avó, cachorro morre | Quadros de força: disjuntores (2º), painéis de relés (6º) |
| 2 | **Ex-rico, ajudante de bicos** [DO BLOCO] | Festas e bebida; golpe e perde tudo | Dinheiro, amigos, nome | Casa de bombas (4º): manômetro, bomba e purga |
| 3 | **Pedreiro-marreteiro** (NOVO, proposta) | Tinha pequena empreiteira com o irmão | Obra desaba, o irmão morre, ele leva a culpa e as dívidas | Escada lacrada (5º): pé de cabra e marretas |
| 4 | **Ex-vigilante noturno** (NOVO, proposta) | Vigia de prédio, trabalho estável por 20 anos | Demitido após um erro que ninguém explica; a mãe doente precisa de remédio | Vigia o corredor (4º), guia o grupo, ouve o monstro |

Ligação com o 3º do bloco ("em branco"): o personagem 3 do bloco pode ser um destes ou outro. **Decisão do Codex.**

## 3. Roteiros de cutscene (proposta; 30 a 45 s cada, 3 a 5 planos)
Estilo comum: câmera na altura dos olhos ou levemente trêmula, cores dessaturadas, ruído de filme, plano fechado em objetos, nunca rosto inteiro do vilão. Ritmo lento, silêncio e um pico de som perto do fim. Pareidolia: um rosto sugerido numa mancha, sombra ou parede, só por 1 a 2 s, sem confirmar. Narração em voz baixa em primeira pessoa (opcional).

**Viúvo (eletricista)**
1. Cozinha clara de manhã, 4 pratos na mesa, o cachorro come ao pé da mesa. (calor)
2. Cozinha na penumbra, uma cadeira vazia e a ração intacta no chão.
3. Garrafa, conta de luz vencida e a coleira pendurada na porta.
4. A ordem de serviço sob a porta. A mancha na parede parece, por um instante, um rosto.
- Áudio: música de rádio distante que some; um latido que não existe. Pico: o telefone toca.
- Prompt-base: "cinematic, handheld, muted warm-to-cold color grade, 35mm film grain, empty kitchen, dog leash on door, shallow depth of field, melancholic, no faces visible, slow pacing".

**Ex-rico**
1. Festa em cobertura, flashes, brinde, luzes quentes.
2. Mesmo local vazio de manhã, copos, ninguém atende o celular.
3. Ele de macacão sujo num banheiro alheio, mãos no cano.
4. Um envelope de dinheiro vivo; ele sorri sem querer. O reflexo na torneira demora a acompanhar.
- Áudio: música alta que vira ruído abafado. Pico: copo quebrando.
- Prompt-base: "luxury party blown out neon to cold grey dawn, empty glasses, plumber's hands, 35mm, shallow focus, regret, reflection slightly delayed".

**Pedreiro-marreteiro**
1. Obra ao sol, tijolos, risadas, dois capacetes.
2. Poeira no ar, silêncio, um capacete no chão.
3. Mão calejada sobre um cartaz de dívida na porta.
4. Parede nova e lisa; por um segundo parece ter relevo de um rosto.
- Áudio: marreta ritmada que para de repente. Pico: desabamento abafado.
- Prompt-base: "construction site, dust, hard daylight turning grey, close on hands and bricks, no faces, subtle face-like stain on new wall, 35mm, tense".

**Ex-vigilante**
1. Guarita à noite, monitores, café, rotina tranquila.
2. Um monitor mostra um corredor; num instante há uma silhueta, depois não.
3. Ele em casa, a mãe tosse, caixa de remédio vazia.
4. O cartão da síndica: "Pagamento adiantado".
- Áudio: estática de monitor. Pico: passos no corredor sem ninguém.
- Prompt-base: "night security booth, CCTV monitors, grainy, pareidolia silhouette on corridor camera for one frame, dim home interior, 35mm noise".

## 4. Ponto final comum (proposta)
Todas as cenas terminam em corte seco para o mesmo plano: a fachada do Edifício Santa Luzia à noite, 23h40, o portão do saguão abrindo e as 4 silhuetas entrando. Depois o jogo segue como a abertura atual (`INTRO_LINES` em `lore.gd`, "A porta do saguão fecha atrás de vocês").
Encaixe técnico: `cutscene.gd`, uma cena por jogador, vista só por ele; todos esperam o fim da mais longa (sugestão: duração igual, ~40 s). Opção "Pular cenas" continua valendo.
