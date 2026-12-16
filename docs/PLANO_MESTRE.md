# MARCADO — Plano mestre do jogo

Este documento descreve o jogo em si: o que ele é e tudo que terá, do início ao fim. No final vêm as etapas de produção para chegar lá. O estado atual do código fica numa seção curta no fim.

**Legenda**
- **[DECIDIDO]**: definido pelo Codex (bíblia em `docs/biblia/`, README e PRs).
- **[PROPOSTA]**: proposto na bíblia ou no código, ainda em revisão.
- **[EM ABERTO]**: sem resposta. Não foi inventado; as perguntas estão na seção 15.
- **[SUGESTÃO NOVA]**: melhoria proposta aqui. Fica só na seção 14 e nada entra sem aprovação.
- **[CÓDIGO]**: já existe no jogo hoje.

---

## 1. O jogo em uma página

**Marcado** é um jogo de terror cooperativo em primeira pessoa (Godot 4.7). Até 4 jogadores [DECIDIDO] entram num prédio abandonado, o Edifício Santa Luzia, contratados para "mais um serviço" de eletricista que paga muito e adiantado. O prédio tem 6 andares, e um elevador de carga é o único caminho para cima.

Um monstro se cola nas paredes. Quem olha para ele é **marcado** e perseguido, e só se livra passando a marca: o marcado leva o monstro até um amigo, e o amigo precisa olhar para ele. Por trás do monstro há um vilão com objetivo: quer 4 pessoas para um ritual, e a voz que contratou os jogadores é a dele.

O jogo é sobre quatro homens arruinados que aceitaram dinheiro fácil, e sobre o que o vilão faz com isso. O susto é o meio; o peso emocional é o centro.

## 2. Pilares [DECIDIDO]

1. **Empatia com os personagens** (o mais importante): mostrar a vida boa antes e a queda depois, para o jogador entender por que cada um está ali.
2. **Empatia com o ambiente:** o jogador sempre sabe onde está.
3. **Vilão com objetivo:** nada de matar por nada. Ele provoca citando a vida dos jogadores ("já estão mortos por dentro"). Odiável e imprevisível.
4. **Áudio em picos:** barulhos aleatórios e espaçados (copo caindo, porta batendo), nunca o tempo todo.
5. **Ritmo e cadência:** mais tensão = mais lento e mais detalhe. O clímax quebra o padrão. Sem pressa para chegar nele.
6. **Imersão sensorial:** narrar escuridão e cheiro de mofo para o jogador lembrar de coisas reais.
7. **Pareidolia:** não descrever tudo; a dúvida faz o trabalho.
8. **Impacto psicológico e final forte:** o jogador não pode achar que foi fácil.
9. **Técnico:** FPS fluido; tarefas e puzzles sempre com solução, sem poços de bug.
10. **Cutscenes:** vídeos feitos com IA fora do jogo.

## 3. História

### 3.1 Premissa [DECIDIDO]
Quatro eletricistas ou quase-eletricistas, sem dinheiro e sem rumo, recebem cada um um envelope com dinheiro adiantado e um endereço, sem assinatura. Uma voz ao telefone sabe detalhes da vida de cada um. Às 23h40 chegam ao Edifício Santa Luzia para ligar a energia e consertar o elevador de carga. A porta do saguão fecha atrás deles.

### 3.2 O prédio e o vilão
- **Decidido pelo Codex:** o vilão quer mais pessoas para sacrificar num ritual. Em certo ponto toma algo ou fecha um pacto com um demônio, fica possuído e persegue ainda mais. O contratante é a voz ao telefone, que é o próprio vilão (opção B). A síndica Celina foi descartada.
- **Proposta do Claude, em revisão [PROPOSTA]:** o vilão é **Otávio**, ex-zelador do prédio, cultista, trancado no quartinho atrás do elevador (emparedado). Hoje é chamado de "o Inquilino". O ritual precisa de **4 pessoas** e da energia do prédio: o circuito de fusíveis, disjuntores e relés é o altar, então os jogadores, ao ligar o prédio, ajudam o ritual sem saber. Já tentou em 1998, 2003, 2011 e 2019, sempre com 4 pessoas, nunca completou. "Ele só quer ser visto" é a mentira que ele conta.
- **Em aberto:** o demônio (nome e aparência) e o que Otávio queria recuperar (família, prédio?). Ver seção 15.

### 3.3 As duas fases do vilão
- **Fase 1, andares 1 a 3:** a voz é calma, quase amigável ("fiquem, eu pago mais"). O monstro é o servo dele: gruda na parede, marca, passa a marca. [PROPOSTA]
- **O pacto, no fim do 3º andar:** com os 3 fusíveis-mestres ligados, a parede nova cede e o circuito do ritual fecha. Cena curta e só por som e pareidolia: luzes caem, o elevador sobe sozinho, a voz muda. [PROPOSTA]
- **Fase 2, andares 4 a 6:** possuído, ele mesmo vira o caçador. Mais rápido e agressivo, mas sempre abaixo do sprint do jogador (teto 5,1 contra 5,6 m/s [DECIDIDO]). Espera menos depois do grito, perde o rastro mais devagar, ouve de mais longe. Provocações pessoais, com o nome do marcado. Voz grave, respiração dupla, olhos vermelhos. [PROPOSTA]

### 3.4 Como a história é contada
- **Cutscenes de vídeo** (abertura de cada personagem, pacto, subidas e finais).
- **Bilhetes** (13 no código atual): lidos com E, na ordem em que cada jogador os encontra. Cada um descobre o mistério em sequência.
- **Pichações** em vermelho escuro (8 a 10 por andar) com pistas e arrepios.
- **Voz do vilão** por telefones, rádios e interfones, em picos.
- **Objetos de "vida antes"** de cada personagem espalhados pelo prédio. [EM ABERTO como será]

## 4. Os quatro protagonistas

Cada jogador escolhe um personagem. Máximo de 4. Voz masculina, gravada pelo Codex. Idades e rostos não foram definidos [EM ABERTO]. Os nomes e as histórias dos dois últimos foram propostos pelo Claude e aprovados pelo Codex, mas continuam revisáveis.

| Personagem | Vida antes | A queda | Por que aceita |
|---|---|---|---|
| **Everaldo**, eletricista viúvo [DECIDIDO, bloco] | Passou em concurso, casa, esposa (Marta), 2 filhos, cachorro (Thor), churrasco de domingo | Marta adoece e morre; ele bebe; filhos vão morar com a avó; o cachorro para de comer e morre | Só tem dívida; o envelope paga adiantado |
| **Rodrigo**, ex-rico [DECIDIDO, bloco] | Festas, bebida, "amigos" | Assina um papel sem ler e perde casa, carro e amigos; vira ajudante de pedreiro, encanador e eletricista em bicos | Dinheiro vivo adiantado |
| **Cláudio**, pedreiro-marreteiro [PROPOSTA] | Trabalha com o irmão e sócio, Ademir | O irmão morre na queda de uma laje; Cláudio fica com a culpa e as dívidas | Dívidas |
| **Wilson**, ex-vigilante noturno [PROPOSTA] | Emprego estável; mãe, Dona Ilda | Demitido após um "alarme falso"; mãe doente sem remédio | Remédio da mãe |

**Papel de cada um nas tarefas em equipe** [PROPOSTA]: Everaldo nos quadros de força e relés; Rodrigo na casa de bombas; Cláudio na escada lacrada (pé de cabra e marretas); Wilson como vigia que ouve o monstro. O jogo hoje não prende ninguém a um papel; isso é decisão futura.

## 5. Abertura: 4 cutscenes de 40 s [DECIDIDO + PROPOSTA]

- Uma por personagem, narrada em primeira pessoa, em português, voz masculina gravada pelo Codex. **Todas com 40 s.** O jogador entra no jogo quando a sua termina. Todas acabam na fachada do prédio às 23h40.
- Estilo [PROPOSTA]: câmera na altura dos olhos, levemente trêmula, cores dessaturadas, grão de filme, rostos nunca inteiros, 5 planos de 8 s, um pico de áudio perto do fim e uma pareidolia (rosto sugerido numa mancha) por 1 a 2 s.
- Roteiros e prompts propostos estão em `docs/biblia/secundario-abertura-4-personagens.md` (PR #4). Eles mostram a vida boa, a queda e o envelope.
- Ferramentas grátis de vídeo e voz: **[EM ABERTO]**. A combinação sugerida (Veo 3 + Hailuo + Speechma + DaVinci) não foi aprovada.

## 6. O percurso, do início ao fim

A estrutura abaixo é o que o código e a bíblia já definem. O prédio tem lógica de prédio: elevador de carga e escada lacrada ficam no mesmo lugar em todos os andares, com corredores em volta para dar a volta fugindo. Pé-direito 2,7 m. Detalhes de ambientação de cada andar além do que está no código são **[SUGESTÃO NOVA]** (seção 14).

### Antes do prédio
Abertura (seção 5) → fachada às 23h40 → ordem de serviço → porta do saguão fecha.

### 1º andar — saguão e moradias (fase 1) [CÓDIGO]
- **Lugar:** saguão, 8 apartamentos (sala + quarto) e 8 quitinetes; paredes cremes com barra verde, piso de cerâmica; portaria de granilite.
- **Objetivo:** achar **5 fusíveis**, sorteados entre 16 armários elétricos a cada partida, e ligar o elevador.
- **Ensina:** lanterna, armário, luz roxa, marca, passar a marca, portas, frestas.
- **Ritmo:** é o mais calmo; primeira aparição do monstro só depois de explorar.
- **Subida:** com todos dentro e ninguém marcado, o elevador fecha e sobe por ~10 s.

### 2º andar — administração (fase 1) [CÓDIGO]
- **Lugar:** escritório da administração: salão com mesas, sala de reunião, arquivo, copa, almoxarifado, quadro de força; reboco com barra de concreto e granilite.
- **Objetivo:** **4 disjuntores** no quadro de força.
- **Narrativa:** onde caem os documentos (planta, lista de eletricistas, cartão de ponto).

### 3º andar — o pacto (fim da fase 1) [PROPOSTA no desenho; ver nota]
- **Objetivo:** **3 fusíveis-mestres**. O código atual coloca os 3 fusíveis-mestres no "último andar"; a bíblia reposiciona o pacto no fim do 3º andar. Como o prédio tem 6 andares, a ligação exata entre essas estruturas é uma decisão de produção [EM ABERTO: quais andares têm quais tarefas].
- **Evento:** a parede nova atrás do elevador cede e acontece o pacto (seção 3.3).

### 4º andar — casa de bombas (fase 2, possuído) [CÓDIGO]
- **Tarefa em equipe:** pelo menos 3 jogadores segurando ao mesmo tempo. Um lê o manômetro (só ele vê o número), um bombeia, um purga; o quarto vigia. Manter a pressão na faixa certa (55 a 65) por 12 s fecha uma etapa.
- Em 4 jogadores, as quatro funções são cobertas; com menos gente, a estação solta vale por 15 s.

### 5º andar — escada lacrada (fase 2) [CÓDIGO]
- **Tarefa:** um segura o pé de cabra e dois marretam alternados (A, B, A, B), 6 marretadas certas por fileira de tijolos.
- **Atmosfera:** os tijolos estão quentes e, do outro lado, ouve-se uma respiração (texto já no código).

### 6º andar — sala de relés, cobertura (fase 2, clímax) [CÓDIGO]
- **Lugar:** cobertura, salão de festas, casa de máquinas e depósito; papel de parede com barra vinho e taco.
- **Tarefa:** cada um cuida de um painel, alguém lê o código no quadro de avisos e os quatro seguram juntos. Com um rato (jogador capturado), vale a trava de 15 s.
- **Clímax:** o monstro está no ponto mais furioso; o elevador de saída fica estreito e com o grupo todo. Daí vêm os finais.

## 7. Sistemas e mecânicas [CÓDIGO, salvo indicação]

### 7.1 Movimento e itens
- Primeira pessoa; lanterna (F); agachar (Ctrl ou C); correr (Shift) com estamina; balanço de câmera.
- **Armários** (23): mire e E. Escondido, o monstro não pega e desiste em 2 s. Se ele vir você entrar, abre e puxa.
- **Frestas** (de lado) e **buracos** (agachado): só jogadores passam; o monstro dá a volta.
- **Garrafa** (G): quebra e atrai o monstro para investigar.
- **Luz roxa** (Q ou botão direito): atordoa o monstro por ~3 s; gasta carga e recarrega.
- **Portas** (E): abrem para dentro; o monstro abre as portas no caminho.
- **Bilhetes e pichações:** leitura com E.
- **Configurações** (Esc): teclas, sensibilidade, FOV, correr e agachar segurando ou apertando uma vez; "Pular cenas".

### 7.2 A marca (sistema central)
- O monstro aparece grudado na parede. Quem o olha é marcado; ele grita, espera 1,6 s e corre (começa em 3,4 m/s e acelera até 4,6 m/s; sprint do jogador 5,6; andando 3,0).
- Passar a marca: o marcado leva o monstro até um amigo, e o amigo olha para ele a menos de 6 m. Quem passou não recebe de volta por 30 s.
- Despistar: o monstro persegue só enquanto vê; vai ao último ponto, procura e desiste (3,5 s sem ver o marcado = desiste e fica um tempo sem marcar).
- Captura: segura a pessoa ~4 s com a câmera saindo do corpo.

### 7.3 Rato, cama elétrica e perda do grupo
- Quem é pego vira **rato** (pequeno, rápido, ignorado pelo monstro).
- Um amigo pega o rato no colo (E), leva até a **cama elétrica** do andar (uma por andar) e liga: em 7 s a pessoa volta, mas o choque faz barulho e chama o monstro.
- Todos viram rato = o grupo perde. A 4ª captura também faz o grupo perder. O anfitrião aperta R para recomeçar.

### 7.4 O monstro fica bravo (rage)
- Cada item achado aumenta a raiva: mais rápido, grito, luzes apagando. Nos andares de cima, anda e corre um pouco mais rápido e perde o rastro mais devagar.
- Fase 2 soma o estado possuído (seção 3.3).

### 7.5 Elevador
- Cabine real atrás das portas, com botão e indicador de andar. Sem energia, as portas só fecham com a cabine vazia.
- Ao apertar: portas fecham, a cabine treme por ~10 s e abre no andar de cima, sem tela preta. Todos precisam estar dentro, e ninguém marcado, para subir.
- Som de "ding" quando abre.

### 7.6 Luzes e energia
- Prédio bem escuro; a lanterna é a luz principal. Lâmpadas piscam, algumas queimadas, e **enlouquecem quando o monstro está perto**.
- Missão do andar completa: as luzes do andar acendem e o monstro some até o próximo andar.

### 7.7 Tarefas em equipe (seção 6, andares 4 a 6) e relés
Descritas nos andares. O host decide o estado; os demais enviam "apertei" e "soltei".

### 7.8 Multiplayer
- Um hospeda e até 4 jogam por IP (porta 7777). O portão só abre com 4 ou mais jogadores (**modo teste** permite jogar sozinho). Número de jogadores: o README ainda cita 4 a 6; a bíblia decide máximo 4 [EM ABERTO a confirmação, seção 15].

## 8. Narrativa em jogo: bilhetes, pichações e vozes

### 8.1 Bilhetes
Existem 13 bilhetes. O texto novo (PR #6, sem síndica) cobre, na ordem que o jogador encontra: ordem de serviço, aviso aos condôminos, recibo do apartamento 000, diário de uma criança, planta com o quartinho riscado, lista de eletricistas (1998, 2003, 2011, 2019: 4 pessoas cada), carta do zelador, cartão de ponto, recorte de jornal de 1998, bilhete na caixa de fusíveis, "sobre a escada", página arrancada do caderno de Otávio e a fita da secretária eletrônica com o nome de um jogador. A reescrita completa e a revisão de tom ainda dependem do Codex [EM ABERTO: textos finais]. Quando o jogador lê tudo: "Agora você sabe o que ele quer: ser visto."

### 8.2 Pichações
8 a 10 por andar, em vermelho escuro, por exemplo "ELE SÓ QUER SER VISTO", "000", "OTÁVIO ESTÁ AQUI", "O ELEVADOR SÓ SOBE", "4 PONTOS, 4 PESSOAS", "QUEM OLHA FICA". Cada andar tem as suas e elas avançam a revelação.

### 8.3 Vozes do vilão [PROPOSTA]
Telefones, rádios e interfones do prédio, em **picos**, nunca contínuas. Fase 1: calma, humana. Fase 2: grave, com a voz do demônio misturada, falando o nome do marcado e usando a vida de cada personagem. **Quantas falas por andar e com qual intervalo: [EM ABERTO].**

### 8.4 "Vida boa antes" dentro do jogo
A bíblia pede mostrar a vida antes e a queda. Como isso aparece no prédio é **[EM ABERTO]**. Ideias na seção 14.

## 9. Os três finais

Estado atual no código [CÓDIGO]; **o final forte pedido pelo Codex ainda não foi desenhado [EM ABERTO]**.

| Final | Como acontece | Texto atual |
|---|---|---|
| **Bom (win)** | Os relés fecham e todos saem pelo elevador sem ninguém marcado | "MUDANÇA CANCELADA. O elevador desceu até a rua e o Inquilino ficou preso. Por enquanto." |
| **Ruim (bad)** | Alguém entra no elevador marcado | "Alguém entrou no elevador marcado. Ele saiu junto com vocês." |
| **Derrota (lose)** | O grupo perde (4ª captura ou todos viram rato) | "O INQUILINO ALUGOU TODOS VOCÊS." |

Direção [PROPOSTA]: com o vilão novo, escapar significa **recusar o sacrifício** (não ficar no prédio). Os 3 finais podem continuar, mas precisam de peso emocional ligado aos 4 personagens (por exemplo, o que cada um volta a ter ou perde). Isso depende da pergunta 1 da seção 15.

## 10. Direção de arte

- **Estilo:** terror realista de prédio decrépito; escuro, neblina com feixe de luz, paredes manchadas, granulado de filme e vinheta mais fortes com o perigo, poeira no ar.
- **Texturas:** fotográficas (ambientCG CC0 e imagens próprias): 1º andar creme com barra verde e cerâmica; 2º reboco com barra de concreto e granilite; último papel de parede com barra vinho e taco. Shader leve de parede.
- **Detalhes do prédio:** rodapé, sanca, vigas, canos, fiação, extintores, janelas tapadas com tábuas, teias, cortinas rasgadas, quadros tortos.
- **Janelas:** o bairro à noite (ruas, postes, carros, casas, prédios com janelas acesas, neblina).
- **Monstro:** pálido e magro, braços e dedos longos, olhos que brilham, boca com dentes; animações de andar, correr curvado, grudar de lado na parede, gritar e cobrir o rosto atordoado. No susto, o rosto aparece em 3D na frente da câmera. Modelo final (Hyper3D ou Blender) é opcional. Variante possuída: olhos vermelhos, rosto mais deformado [PROPOSTA].
- **Jogadores:** eletricistas em 3D (capacete amarelo, macacão colorido, animações de andar, correr, agachar e morrer). Rostos e roupas dos 4 personagens: [EM ABERTO].
- **Modelos:** Biblioteca 3D e Hyper3D (cama elétrica, quadro de fusíveis, TV, rádio, telefone, cômoda, armário de aço etc.). Créditos em `CREDITOS.md`.

## 11. Áudio

- **Regra [DECIDIDO]:** picos espaçados e aleatórios, nunca contínuo.
- **Hoje [CÓDIGO]:** tudo por código em `sfx.gd`: eco de prédio vazio, rangidos, batidas, gotas, porta batendo, sussurros; respiração do monstro (só de perto), estalos ao correr; coração que acelera com a proximidade; música de perseguição; som abafado no armário; "ding" do elevador.
- **A fazer [PROPOSTA]:** narração das 4 aberturas (voz do Codex); falas do vilão (fase 1 humana, fase 2 grave com respiração dupla e sussurros sem ele por perto); música de perseguição mais agressiva na fase 2; trocar sons gerados por sons de verdade onde valer a pena (`assets/sons/LEIA-ME.md`).
- **Mapa de ritmo:** quantos picos por andar e a cada quanto tempo: [EM ABERTO].

## 12. Interface e progressão

- **Menu** com foto da rua à noite; hospedar, entrar por IP, modo teste, engrenagem de configurações; escolha de personagem [A FAZER].
- **HUD:** fusíveis/itens do andar, mira, estamina, barra de luz roxa, estado da marca, tarefas de equipe.
- **Progressão:** andar a andar; cada andar tem um objetivo que, ao fechar, acende as luzes, tira o monstro de cena e libera o elevador. Dificuldade cresce por andar e por item achado; a fase 2 é mais difícil. Dificuldade escolhida pelo jogador: **[SUGESTÃO NOVA]**.
- **Fim de partida:** final (seção 9) e reinício pelo anfitrião (R).

## 13. Etapas de produção

Cada etapa tem objetivo, tarefas, critério de pronto e dependências.

### Etapa 0 — Organizar a base
Mesclar na `main` os PRs abertos (bíblia, vilão em duas fases, textos novos, tarefas em equipe, bots) na ordem que o Codex aprovar. Pronto quando os testes passam na `main`.

### Etapa 1 — Decidir o que está em aberto
Responder as perguntas da seção 15 e registrar em `docs/biblia/decisoes.md`. Pronto quando só sobrar o que for futuro. Depende do Codex.

### Etapa 2 — Jogo justo e sem travas
Corrigir o que o teste com bots achou (seção 16): vão do elevador estreito, quinas e portas abertas que prendem, mortes rápidas demais (marca a 0,7 a 3 m e captura em ~2 s), erros de `look_at()`. Pronto quando 4 bots terminam partidas sem empurrão e o tempo de sobrevivência fica numa faixa combinada. Mudança de mecânica só com registro em `decisoes.md`.

### Etapa 3 — Enredo final em texto
Reescrever bilhetes, pichações, ordem de serviço, cenas e finais com a lore nova; objetos de "vida antes". Pronto quando o Codex aprova todos os textos e nenhuma menção à síndica sobra. Depende da Etapa 1.

### Etapa 4 — Personagens e escolha no menu
Tela de escolha, 4 personagens com visual próprio, papéis nas tarefas, rede. Pronto quando 4 clientes escolhem personagens diferentes e a partida começa.

### Etapa 5 — Vilão com voz
Falas por telefone, rádio e interfone, com limite por andar; frases com a vida de cada personagem; variante visual possuída. Depende das Etapas 3 e 4 e das gravações.

### Etapa 6 — Ritmo e áudio
Diretor de ritmo (calma, tensão crescente, pico); revisar `sfx.gd` contra o pilar; lista de picos por andar. Pronto quando uma partida real tem picos espaçados e o Codex aprova.

### Etapa 7 — Final forte
Desenhar, escrever e implementar o final e a cena final; testar os 3 caminhos. Depende das Etapas 1, 3 e 5.

### Etapa 8 — Cutscenes de vídeo
Escolher ferramentas grátis, gravar narrações, gerar vídeos e encaixar em `cutscene.gd`, mantendo o "pular cenas". Depende das Etapas 1 e 4.

### Etapa 9 — Arte e modelos finais
Monstro e possuído; 4 personagens; objetos de "vida antes"; créditos. Sem queda de FPS acima do limite da Etapa 10.

### Etapa 10 — Desempenho, rede e QA final
Medir FPS real com janela por andar (incluindo modo leve); jogo pela internet sem abrir porta (noray); teste com 4 humanos; suíte completa e bots com 1 a 4 jogadores. Pronto quando a meta de FPS é atingida e 3 partidas completas rodam sem trava.

### Marcos
M1 base limpa (0 e 1) · M2 jogo justo (2) · M3 história completa (3, 4, 7) · M4 voz e ritmo (5, 6) · M5 pacote final (8, 9, 10).

## 14. [SUGESTÕES NOVAS] — separadas do que já está decidido

Nada daqui está aprovado.

**Para o jogo em si**
1. **"Vida antes" por objetos:** cada personagem tem 2 a 3 objetos em andares diferentes (coleira do Thor, foto da Marta; taça e cartão de festa; foto do irmão e marreta; crachá de vigia e receita da mãe). O jogador toca e ouve uma linha curta em off.
2. **Diário do personagem:** ao ler bilhetes, o jogador ganha uma linha na ficha ("o que o Everaldo lembra"). Mostra a vida antes sem cutscene.
3. **Vilão que reage às suas escolhas:** a voz comenta se o grupo abandonou um rato, se alguém passou a marca para quem já fugiu, e assim por diante. Imprevisível sem ser aleatório demais.
4. **Cada andar com uma "assinatura" sensorial:** cheiro de mofo no 1º, papel e toner no 2º, fumaça de vela perto do pacto, ferrugem e água nas bombas, pó de tijolo na escada, perfume velho na cobertura (descritos em texto e som, sem mostrar demais).
5. **Aviso antes da marca:** um segundo de sinal (som baixo, luz piscando) antes do grito, para evitar morte "injusta" sem tirar o susto.
6. **Marca com distância mínima:** sem marcar a menos de 2 m logo depois de aparecer.
7. **Elevador sem engarrafamento:** vão mais largo e marcas no chão.
8. **Tutorial curto no 1º andar** para ensinar passar a marca.
9. **Ponto de reencontro por andar:** uma luz fixa e segura.
10. **Dificuldade ajustável** (pausa do grito, velocidade, número de ratos).
11. **Modo espectador** para quem morre.
12. **Acessibilidade:** legendas para vozes e picos, opção de reduzir granulado e piscadas.
13. **Ferramentas de produção:** relatório automático dos bots por commit; painel de depuração com FPS e estado do monstro.

## 15. Perguntas em aberto (não foram inventadas)

1. **Final forte:** como é? Os 3 finais (win/bad/lose) continuam? Deve combinar com o vilão novo (recusar ficar no prédio?).
2. O pacto no fim do 3º andar e o ritual de 4 estão aprovados?
3. **Demônio:** nome e aparência? O que Otávio queria recuperar?
4. Como cada personagem mostra a "vida boa antes" dentro do jogo?
5. Quais ferramentas grátis para vídeo e voz?
6. Quantos picos de áudio por andar, em que intervalo, e quantas falas do vilão por andar?
7. O cenário continua o Edifício Santa Luzia?
8. Os nomes e as histórias dos 4 personagens estão bons? Idades e rostos?
9. **Número de jogadores:** o README diz 4 a 6, a bíblia diz máximo 4. Qual vale?
10. Quais tarefas ficam em quais andares (o pacto no fim do 3º versus os fusíveis-mestres no último)?
11. Ordem de mesclagem dos PRs abertos.
12. Meta de FPS e hardware mínimo.
13. Versão alvo e se haverá demo.

## 16. Estado atual e achados do teste com bots (resumo)

- **Versão 0.8.6 na `main`.** Os PRs #1 a #8 estão abertos e a bíblia só existe no PR #4. Funcionam: prédio de 6 andares, mecânicas da seção 7, vilão em duas fases (PR #7), tarefas em equipe (PR #5), textos novos (PR #6) e bots (PR #8). Os 9 testes do repositório passam.
- **Teste com bots:** com 4 bots, os finais bom, ruim e de derrota disparam e o pacto ocorre em todas as rodadas; partidas inteiras com 2 e 3 jogadores chegaram ao 6º andar.
- **Problemas achados:**
  1. Vão do elevador estreito: só passa quem entra perto do centro (z de 14,5 a 15,3); com 4 no hall, bots se prenderam.
  2. Folhas de porta abertas e quinas prendem no corredor de 2 m (1º andar perto de (14,0; 21,4), (41,2; 10,3), (26,1; 7,2), (40,4; 21,5)).
  3. Mortes rápidas: o monstro marca a 0,7 a 3 m e captura em ~2 s; o grupo de 4 bots perdeu em 5 a 14 min.
  4. Fase 2 sozinho: 9 min para 2 de 3 etapas das bombas e 31 capturas.
  5. Não coberto: relés com 1 a 3 jogadores, escada com 1 jogador, grupo de 4 com um rato nos relés.
  6. FPS real não foi medido (teste headless acelerado 6x).
  7. O bot não usa luz roxa, garrafa nem frestas; erros de motor em `monster.gd` (`look_at()` nas linhas 405 e 464).
