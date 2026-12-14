# Abertura: 4 personagens e 4 cutscenes narradas (PROPOSTA, aguarda decisão do Codex)

Legenda: **[DECIDIDO]** pelo Codex, **[PROPOSTA]** do Claude.

## Decisões já tomadas [DECIDIDO]
- Dois personagens do bloco (viúvo e ex-rico) e os dois novos (pedreiro-marreteiro e ex-vigilante) servem. O 3º do bloco segue em aberto.
- Dona Celina **não** é a contratante. **Opção B escolhida**: envelope com dinheiro e a voz ao telefone; o contratante é o próprio vilão.
- Nomes dos 4 delegados ao Claude (definidos abaixo, revisáveis). A voz é masculina e o Codex grava as narrações. Ferramentas de vídeo: **ainda não decidido** ("por enquanto não").
- Cada jogador escolhe o seu personagem. Máximo de 4 jogadores.
- A cutscene é um vídeo em que o personagem narra a própria história em primeira pessoa, em português. Todos com a mesma duração. O jogador entra no jogo quando a sua cena acaba.
- Ferramentas de vídeo e voz precisam ser gratuitas.

## 1. Quem contrata: opção B escolhida [DECIDIDO]; alternativas descartadas A e C
Em todas: as 4 pessoas são "gente que ninguém procura", recebem dinheiro adiantado e um endereço, e chegam ao Edifício Santa Luzia às 23h40.

- **A. O proprietário (Sr. Prado).** O dono vai vender o prédio e precisa da energia ligada para a vistoria em 3 dias. Paga muito porque equipes anteriores fugiram, e adiantado para ninguém desistir. Vilão: o Inquilino é o morador que se recusa a sair e não quer a venda; usa os jogadores para "reabrir" o prédio. Ponto fraco: contratante humano comum e pouco misterioso.
- **B. A voz que já sabia de tudo (recomendada).** Cada um recebe um envelope com dinheiro e um endereço, sem nome e sem assinatura. Uma voz ao telefone sabe detalhes da vida de cada um. O contratante é o próprio vilão: ele atrai quem já está "morto por dentro" porque precisa de novos moradores. Isso explica o pagamento alto e adiantado (isca) e prepara a provocação sobre as vidas deles. Ponto forte: liga contratante, vilão, empatia e prédio num fio só, e resolve o motivo concreto do vilão.
- **C. A prefeitura/terceirizada.** Uma empresa de reparos contratada para um laudo de interdição paga adicional de risco. Vilão ligado ao passado do prédio. Ponto fraco: impessoal, enfraquece a empatia.

Escolhida: **B** (detalhes do vilão em `03-vilao.md`). Os textos narrados abaixo terminam de forma que serve a A, B ou C ("chegou um envelope com dinheiro adiantado e um endereço").
Obs.: a síndica Celina e os bilhetes dela em `scripts/lore.gd` teriam que ser reescritos depois da escolha (não nesta tarefa).

## 2. Os 4 personagens [PROPOSTA nos novos]
| # | Personagem | Perda | Papel no co-op (andares atuais) |
|---|---|---|---|
| 1 | **Everaldo**, eletricista viúvo (bloco) | Esposa, filhos (vão para a avó), cachorro | Quadros de força: disjuntores (2º), relés (6º) |
| 2 | **Rodrigo**, ex-rico, ajudante de bicos (bloco) | Dinheiro, amigos, nome | Casa de bombas (4º) |
| 3 | **Cláudio**, pedreiro-marreteiro (irmão: Ademir) | Irmão e sócio, morto na queda da laje; ficou com a culpa e as dívidas | Escada lacrada (5º): pé de cabra e marretas |
| 4 | **Wilson**, ex-vigilante noturno (mãe: Dona Ilda) | Emprego após um "alarme falso"; mãe doente sem remédio | Vigia do corredor, ouve o monstro |

Nomes definidos pelo Claude por delegação do Codex; esposa Marta e cachorro Thor do Everaldo. Trocar à vontade.

## 3. Roteiros: 5 planos de 8 s = 40 s cada [PROPOSTA]
Estilo comum: câmera na altura dos olhos, levemente trêmula; cores dessaturadas; grão de filme; rostos nunca inteiros; silêncio e som ambiente, com 1 pico de áudio perto do fim; **pareidolia**: um rosto sugerido numa mancha ou sombra por 1 a 2 s, sem confirmar. O Codex grava a voz (masculina) de cada um: grave e cansada, devagar, com pausas. Texto de ~80 palavras com pausas cabe em 40 s.

### 1) Everaldo, eletricista viúvo
Narração: "Eu passei no concurso de eletricista no mesmo ano em que a Marta e eu compramos a casa. Dois filhos, o Thor deitado no pé da mesa, domingo de churrasco. Aí a Marta adoeceu. Seis meses depois, a casa ficou grande demais. Eu comecei a beber, as crianças foram morar com a avó, e o Thor parou de comer. Eu não vi quando ele se foi. Hoje eu só tenho dívida. Chegou um envelope com dinheiro adiantado e um endereço. Eu nunca perguntei por quê."
Planos: (1) cozinha clara, mesa posta; (2) cachorro no pé da mesa, cadeira vazia; (3) ração intacta e garrafa; (4) coleira na porta, conta vencida; (5) envelope sob a porta, mancha na parede parece um rosto.
Áudio: rádio distante que some. Pico: telefone toca.
Prompt-base: "cinematic handheld, muted warm-to-cold grade, 35mm film grain, empty kitchen, dog leash hanging on door, envelope under door, no faces visible, melancholic, slow pacing".

### 2) Rodrigo, ex-rico
Narração: "Eu nunca contei o preço de nada. Festa toda sexta, champanhe, gente que me chamava de amigo. Numa noite assinei um papel que não li. Na manhã seguinte não tinha mais casa, nem carro, nem telefone tocando. Os amigos sumiram primeiro. Hoje eu carrego cano, abro vala, conserto a fiação dos outros. Aí chegou um envelope com dinheiro vivo, adiantado, e um endereço. Eu sabia que era estranho. Aceitei mesmo assim."
Planos: (1) festa em cobertura, flashes; (2) a mesma sala vazia de manhã, copos; (3) celular tocando sem ninguém; (4) mãos sujas num cano; (5) envelope de dinheiro, reflexo na torneira atrasado.
Áudio: música alta virando ruído abafado. Pico: copo quebrando.
Prompt-base: "luxury party neon turning to cold grey dawn, empty glasses, plumber's dirty hands, 35mm grain, reflection slightly delayed, no clear faces".

### 3) Cláudio, pedreiro-marreteiro
Narração: "Meu irmão e eu levantamos a primeira obra da nossa empreiteira com as próprias mãos. Dois capacetes e um sonho. No dia da laje, eu estava do outro lado do prédio. Ouvi o barulho antes de entender. Ele não saiu. A culpa ficou comigo, e as dívidas também. Fiquei um ano sem pegar num tijolo. Hoje eu bato em parede para quem pagar. Chegou um envelope com dinheiro adiantado e um endereço. Não fiz perguntas."
Planos: (1) obra ao sol, dois capacetes; (2) poeira e silêncio; (3) capacete no chão; (4) aviso de cobrança na porta; (5) parede lisa nova, relevo que lembra um rosto.
Áudio: marreta ritmada que para de repente. Pico: desabamento abafado.
Prompt-base: "construction site hard daylight to grey dust, close on hands and bricks, two helmets, no faces, subtle face-like relief on new wall, 35mm".

### 4) Wilson, ex-vigilante
Narração: "Vinte anos de guarita. Eu conhecia o barulho de cada prédio à noite. Num turno vi uma sombra no monitor do corredor, dei o alarme, e me demitiram por alarme falso. Ninguém quis me ouvir. Minha mãe tosse a noite inteira e o remédio acabou ontem. Eu aprendi que quem vigia os outros ninguém vigia de volta. Aí chegou um envelope com dinheiro adiantado e um endereço. Pela primeira vez, alguém me procurou."
Planos: (1) guarita, monitores, café; (2) silhueta no corredor por 1 quadro; (3) carta de demissão; (4) mãe tossindo, caixa de remédio vazia; (5) envelope sobre a mesa.
Áudio: estática de monitor. Pico: passos sem ninguém.
Prompt-base: "night security booth CCTV grain, one-frame silhouette in corridor camera, dim home, 35mm noise, no clear faces".

## 4. Final comum e encaixe [PROPOSTA]
Todas terminam no mesmo corte: fachada do Edifício Santa Luzia, 23h40, o portão abre. Depois o jogo segue com a abertura atual (`INTRO_LINES`). Cada jogador vê só a sua; como todas duram 40 s, ninguém espera. Encaixe técnico em `cutscene.gd` (futuro; não implementado).

## 5. Ferramentas gratuitas, PENDENTE: o Codex disse "por enquanto não" à combinação (dados de maio/2026 de um comparativo de terceiros; conferir antes de usar)
Vídeo: geradores gratuitos fazem clipes de 4 a 10 s, então cada cena = 5 clipes de ~8 s montados. 4 cenas = 20 clipes.
- **Veo 3 (Google)**: 3 vídeos/24 h, até 8 s, 1080p, sem marca; melhor qualidade, mas só 3 por dia (20 clipes = ~7 dias). Boa para os planos principais.
- **Hailuo 02 (MiniMax)**: muitos clipes com marca d'água e 5 limpos/dia, 6 s, 720p; fila lenta. Bom para testes e variações.
- **Kling**: 6/dia, 5 s, marca d'água; melhor consistência de personagem.
- **Pika, Luma, Sora, Runway**: poucos créditos (cerca de 5 a 30 clipes/mês ou só no cadastro), marca d'água.
Voz em português do Brasil: **Speechma** (sem cadastro, 2.000 caracteres por vez, uso comercial dito permitido, sem marca citada); cada narração de ~450 caracteres cabe. Alternativas semelhantes: TTSMP3, Speechgen.
Montagem: **DaVinci Resolve** ou **CapCut** (grátis) para juntar clipes, voz e som.
**Combinação recomendada:** Veo 3 (planos principais, 3 por dia) + Hailuo (variações e testes) + Speechma (voz) + DaVinci Resolve. Resultado: 4 cenas de 40 s em cerca de 1 semana, sem pagar. Limites mudam: confirmar nas páginas oficiais, em especial uso comercial e marca d'água.

## 6. A voz ao telefone na abertura [PROPOSTA]
Opcional: no último plano de cada cena, um telefone toca e uma voz baixa diz só o nome do personagem ("Everaldo."). Mostra que ele já os conhecia. Ver `03-vilao.md`.
