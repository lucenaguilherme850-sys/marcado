# Marcado

Jogo de terror co-op para 4 a 6 jogadores, feito no Godot 4.7.
O monstro se cola nas paredes, dá o susto em quem olha para ele e persegue só essa pessoa. Para se livrar, você faz um amigo olhar também.

Protótipo em blocos cinza (versão 0.9.0): rede, fusíveis, monstro em 3D, armários, configurações e clima de terror já funcionam.

## O que já tem

- Prédio com lógica de prédio: o elevador de carga e a escada lacrada ficam no mesmo lugar em todos os andares, com corredores em volta (dá para dar a volta fugindo). 1º andar: saguão, 8 apartamentos (sala + quarto) e 8 quitinetes. 2º andar: escritório da administração (salão com mesas, reunião, arquivo, copa, almoxarifado, quadro de força). Último andar: cobertura da síndica, salão de festas, casa de máquinas e depósito. Os móveis ficam encostados na parede, virados para dentro do cômodo.
- Armários (23) para se esconder: mire e aperte **E**. Escondido, o monstro não te pega e desiste em 2 s.
- Os 5 fusíveis são sorteados entre 16 caixas a cada partida.
- Configurações (engrenagem no menu ou **Esc** durante a partida): trocar teclas (vale botão do mouse), sensibilidade, inverter mouse, campo de visão, e correr/agachar segurando ou apertando uma vez. Fica salvo no computador de cada jogador.
- Primeira pessoa com lanterna (F), agachar (Ctrl ou C), correr com estamina (Shift) e balanço de câmera.
- Multiplayer: um hospeda e até 5 entram pelo IP (porta 7777).
- Mínimo de 4 jogadores: o portão vermelho só abre quando o anfitrião aperta ENTER com 4 ou mais.
- 5 fusíveis amarelos em cima de caixas nos apartamentos. Mire e aperte **E**.
- Com os 5 fusíveis, o elevador fica verde. Todos precisam entrar nele para escapar.
- O monstro vaga, gruda de lado nas paredes e, quando alguém olha para ele, grita e marca essa pessoa.
- Depois do grito, o monstro espera 1,6 s antes de correr. Ele começa devagar (3,4 m/s) e acelera até 4,6 m/s. Correndo (5,6 m/s) dá para fugir; andando (3,0 m/s), não.
- Passar a marca: o marcado leva o monstro até um amigo, e o amigo olha para ele a menos de 6 m. Quem passou não pode receber de volta por 30 s.
- Luz roxa: aperte **Q** (ou o botão direito do mouse) e aponte a lanterna para o monstro. A luz especial roxa o atordoa por uns 3 s, tempo de fugir. Ela gasta carga (barra roxa) e recarrega sozinha.
- Despistar: o monstro só persegue enquanto te vê. Se perder de vista, vai até onde te viu por último, procura um pouco e desiste. Armário faz ele desistir mais rápido.
- Morte: quando ele pega alguém, segura a pessoa por uns 4 s (a câmera sai do corpo e mostra o monstro em cima). Os jogadores agora são um eletricista em 3D (Hyper3D) com animações de andar, correr, agachar e morrer.
- Missão do andar completa: as luzes do andar acendem todas e o monstro some até o próximo andar.
- Janelas de verdade: pelas janelas dá para ver o bairro de noite, com ruas, postes, árvores, carros, casas e prédios com janelas acesas, e neblina. Tudo "sem sombreamento" e em MultiMesh, para pesar pouco (`scripts/exterior.gd`).
- Atalho de teste: **F9** completa o andar na hora e sobe para o próximo (no último andar, vence). Teste: `tests/skip_test.gd`.
- Portas de verdade: vão de 1 m com batente, folha inteira que abre e fecha com **E** (com animação e colisão). Algumas começam abertas. O monstro abre as portas no caminho. (Corrigido: o modelo da porta era esticado no eixo errado e virava uma tábua fina no meio do vão.)
- Bairro mais realista: telhados de duas águas, lojas com porta de aço e marquise, sacadas, ar-condicionado, caixa d’água, antenas, postes de concreto com fios, árvores de copa cheia, asfalto remendado, calçada de lajota, faixas de pedestre, bueiros, lixeiras, hidrantes, orelhão, ponto de ônibus e carros com rodas e faróis.
- Dentro do prédio: interruptores e tomadas, quadros (alguns tortos), tapetes embaixo das mesas, papéis no chão, teias de aranha nos cantos e cortinas rasgadas nas janelas.
- Ideias do The Outlast Trials: frestas na parede (passa de lado) e buracos (passa agachado) com **E**, que só os jogadores usam (o monstro dá a volta); barulho atrai o monstro (correr, porta, garrafa); **G** joga uma garrafa que quebra e o manda investigar; ele investiga barulhos e, se te VIR entrar no armário, abre e te puxa. Teste: `tests/outlast_test.gd`.
- Ideias do Devour: quem é pego vira um **rato** (pequeno e rápido, o monstro ignora). Um amigo pega o rato no colo (**E**), leva até a **cama elétrica** do andar (uma por andar) e liga: em 7 s a pessoa volta, mas o choque faz barulho e chama o monstro. Se todos virarem rato, o grupo perde. A cada item achado o monstro fica mais bravo (mais rápido, grito e luzes apagando). Jogando sozinho (modo teste), o rato volta sozinho. Teste: `tests/devour_test.gd`.
- Caixas de fusível viraram armários elétricos de metal com porta, alça, placa de perigo e conduíte.
- Texturas fotográficas da Biblioteca 3D (ambientCG CC0 e imagens do jogo) em todo o prédio, com um shader leve de parede (`shaders/parede.gdshader`): 1º andar creme com barra verde e piso de cerâmica; 2º reboco com barra de concreto e granilite; último papel de parede com barra vinho e taco. Portaria de granilite; rua com asfalto, calçada e pastilhas.
- Portas abrem para dentro do cômodo, com a dobradiça na face da parede (antes sumiam dentro da parede).
- Modelos novos: cama elétrica, quadro de fusíveis e fusível (Hyper3D) e TV, rádio, telefone, cômoda, criado-mudo, armário de aço, lixeira, plantas e cadeira de rodas (Biblioteca 3D).
- Menu inicial novo, com a foto da rua à noite.
- Testes podem usar outra porta: `MARCADO_PORTA=7799`.
- Despistar: se o monstro perder o marcado de vista por 2,5 s (3 s se ele se escondeu num armário; o armário faz barulho), ele desiste e fica um tempo sem marcar ninguém.
- O grupo perde quando todos viram rato ao mesmo tempo (o contador de capturas é só informativo). O anfitrião aperta **R** para jogar de novo.
- Clima de terror: prédio bem escuro (a lanterna é a principal luz), neblina com feixe de luz, paredes manchadas, lâmpadas que piscam, algumas queimadas, e **lâmpadas que enlouquecem quando o monstro está perto**. Granulado de filme e vinheta na tela, mais fortes quando o perigo aumenta. Poeira no ar.
- Monstro em 3D feito por código: corpo pálido e magro, braços e dedos compridos, olhos que brilham no escuro e boca com dentes. Tem animação de andar, correr curvado, grudar de lado na parede de braços abertos, gritar com a mandíbula aberta e cobrir o rosto quando atordoado. No susto, o rosto dele aparece em 3D na frente da câmera. Mais tarde dá para trocar por um modelo feito no Hyper3D ou Blender.
- Seis andares. No 1º andar vocês acham 5 fusíveis e ligam o elevador. Com todos dentro e ninguém marcado, ele sobe: no 2º são 4 disjuntores, no 3º são 3 fusíveis-mestres, e do 4º ao 6º há tarefas em equipe; só no último dá para escapar. Em cada andar há uma escada lacrada com tijolos (aperte **E** para examinar). Os mapas ficam em `scripts/floors.gd`, gerados por `tools/make_floors.gd` (rode com o Godot: `--headless -s tools/make_floors.gd`).
- O monstro grudado na parede agora aparece inteiro, de braços e pernas abertos, com um brilho pálido para dar para ver de longe.
- Animações: os outros jogadores aparecem como eletricistas (capacete amarelo, macacão colorido) que balançam braços e pernas ao andar e se agacham; as portas do elevador deslizam quando há energia e fecham na viagem.
- Cenas simples sobre tela preta: abertura, subida do elevador e os três finais. Espaço, Enter, E ou clique pulam. Dá para desligar tudo em Configurações ("Pular cenas").
- Pichações nas paredes (8 a 10 por andar) com pistas e arrepios, e um "ding" quando o elevador abre.
- Paredes de reboco pintado com barra escura, tinta descascando e manchas de umidade; piso de granilite e teto manchado (texturas em `assets/texturas`, feitas por `tools/make_textures.gd`). `tools/screenshot.gd` tira fotos do prédio para conferir.
- Corrigido: listras pretas que apareciam nas paredes em placas de vídeo mais simples (sombra da lanterna e das lâmpadas).
- Elevador de verdade: a cabine fica atrás das portas, dá para entrar e andar dentro. O botão e o indicador de andar ficam lá dentro. Ao apertar, as portas fecham, a cabine treme por uns 10 segundos e as portas abrem no andar de cima, sem tela preta e sem teleporte (o andar novo é montado do lado de fora enquanto as portas estão fechadas). Sem energia, as portas só fecham com a cabine vazia.
- Detalhes do prédio (`scripts/details.gd`, só visual, sem colisão): rodapé e sanca em todas as paredes, vigas no teto com pilastras, canos (dutos de ar no escritório), fiação com caixas de passagem, prumadas nos cantos, janelas tapadas com tábuas e luar nas frestas, quadros de luz e extintores. Tudo em MultiMesh e sem sombra, para pesar pouco.
- Modo leve automático em placas simples (quando o Godot usa OpenGL): só as 3 lâmpadas mais perto fazem sombra, sem brilho (glow) e sem MSAA. Na Intel HD 5500 o jogo foi de ~9 para ~29 FPS.
- Dificuldade: nos andares de cima o monstro anda e corre um pouco mais rápido e perde o rastro mais devagar.
- Modelos 3D opcionais: coloque arquivos `.glb` em `assets/modelos/` (veja o LEIA-ME de lá) para trocar o monstro e os móveis.
- História (Edifício Santa Luzia, vocês são eletricistas contratados para "mais um serviço"): 13 bilhetes espalhados pelas paredes, lidos com **E**. Cada jogador descobre o mistério em ordem, na sequência em que lê. Há dois finais no elevador: sair sem ninguém marcado, ou entrar marcado e levar o monstro junto. O texto está em `scripts/lore.gd`, fácil de editar. Tem também detalhes escondidos para descobrir jogando.
- Sons (todos gerados por código, sem licença de terceiros): eco de prédio vazio, rangidos, batidas, gotas, porta batendo e sussurros aleatórios; respiração do monstro (só de perto) e estalos quando ele corre; coração que acelera quanto mais perto ele está; música de perseguição; som abafado dentro do armário.
- Para trocar por sons de verdade, veja `assets/sons/LEIA-ME.md`. Créditos em `CREDITOS.md`.

## Como testar

1. Abra a pasta no Godot 4.7.2 ou mais novo e aperte F5.
2. Um jogador clica em **Hospedar partida**. Os outros digitam o IP dele e clicam em **Entrar**.
3. Para testar sozinho, marque **Modo teste** antes de hospedar.

Na mesma casa (mesma rede), use o IP local do anfitrião (por exemplo 192.168.0.10).
Pela internet, o anfitrião precisa liberar a porta 7777 (UDP) no roteador. Isso será resolvido na fase seguinte com o noray.

### Testes automáticos

Regras do monstro, marca e fusíveis:

```
godot --path . -s res://tests/smoke_test.gd
godot --headless --path . -s res://tests/settings_test.gd
```

Rede com vários jogadores:

```
godot --headless --path . -- --host --name=Ana --autostart --quit-after=9
godot --headless --path . -- --join=127.0.0.1 --name=Bia --quit-after=8
```

Cada instância imprime uma linha `[TESTE]` com quantos jogadores viu e se a partida começou.

## Estrutura

- `scripts/network.gd`: conexão, lista de jogadores, regra do mínimo de 4 e controles.
- `scripts/main.gd`: menu, saguão e início da partida.
- `scripts/world.gd`: mapa em blocos cinza, luzes e spawn dos jogadores.
- `scripts/player.gd`: movimento, lanterna, agachar, estamina e balanço de câmera.
- `scripts/hud.gd`: fusíveis, mira e estamina.

- Ao pegar o último item o monstro não some mais: fica furioso até todos entrarem no elevador, e quem estiver marcado não entra (no último andar, entrar marcado dá o final ruim).
- Pegar um item exige outro jogador (que não seja rato) a até 6 m da caixa; jogando sozinho não precisa.
- Recomeçar com **R** devolve a forma humana a todos.
- Seis andares: os três novos (casa de bombas, escada lacrada e sala de relés) têm tarefas em equipe feitas segurando **E** nas estações (`scripts/tasks.gd`, teste em `tests/tasks_test.gd`). Com menos gente que papéis, a estação solta continua valendo por 15 s.
- 2º andar dividido em salas, banheiros e cozinhas detalhados, pastilha, cobogó, tanque com varal e nomes nas portas.
- Balanceamento: monstro nunca passa de 5,1 m/s na perseguição (sprint = 5,6 m/s, estamina de 6 s), luz roxa precisa de 0,6 s para atordoar e dura ~3 s de carga (recarrega em ~25 s), monstro anda mais e fica menos tempo parado na parede.
- Pé-direito de 2,7 m (era 3,0). Algumas geladeiras viraram cozinha (pia e fogão, letra `f`) e, no 1º andar, algumas estantes viraram banheiro (vaso e pia, letra `w`).
