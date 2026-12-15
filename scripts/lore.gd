extends RefCounted
## A história do prédio. Os bilhetes são lidos na ordem em que cada jogador os encontra,
## então o mistério se revela aos poucos. {nome} vira o nome de um jogador da partida.

const AD_TITLE := "ORDEM DE SERVIÇO"
const AD_TEXT := "Edifício Santa Luzia, centro. Elevador de carga parado, falta de energia.\nPagamento em dinheiro, na hora. Tratar com Dona Celina.\n\nVocês são eletricistas. É só mais um serviço.\nDesta vez, não."

const INTRO := "Só mais um serviço de eletricista: ligar a energia e consertar o elevador.\nMas o prédio não está vazio. Achem os 5 fusíveis."

const FLOOR_INTRO := [
	INTRO,
	"2º ANDAR. O elevador subiu e parou. Aqui o quadro de força está desligado: achem os 4 disjuntores.",
	"3º ANDAR. Atrás do elevador há uma parede nova, mais clara que as outras. Achem os 3 fusíveis-mestres.",
	"CASA DE BOMBAS. A água precisa subir. Um lê o manômetro, um bombeia, um purga e alguém vigia o corredor.",
	"ESCADA LACRADA. Um segura o pé de cabra e dois marretam alternados. Cada batida ele ouve.",
	"SALA DE RELÉS. Cada um num painel. O código está no quadro de avisos. Liguem os quatro juntos.",
]

const NOTES := [
	{"title": "ORDEM DE SERVIÇO", "text": "Serviço: religar a energia do Edifício Santa Luzia e consertar o elevador de carga.\nLevar lanterna e fusíveis de reserva.\nPagamento em dinheiro, ao final.\n\n- Celina, síndica"},
	{"title": "AVISO DA SÍNDICA", "text": "Condôminos: é PROIBIDO olhar para as paredes depois das 22h.\nQuem ouvir batidas não deve responder.\n\n- Celina, síndica"},
	{"title": "RECIBO DE ALUGUEL", "text": "Apartamento 000\nValor: o de sempre. Pago em dia, todo mês, desde 1979.\n\nO prédio não tem apartamento 000."},
	{"title": "DIÁRIO DE UMA CRIANÇA", "text": "O moço da parede não é mau. Ele só é sozinho.\nEle só quer que alguém olhe pra ele.\nMamãe disse pra eu não olhar. Mas eu olhei um pouquinho."},
	{"title": "PLANTA DO PRÉDIO", "text": "Atrás do elevador há um quartinho riscado a caneta vermelha.\nEscrito ao lado: \"OTÁVIO, zelador. Fechar com parede.\"\nNenhuma assinatura de conferência."},
	{"title": "LISTA DE ELETRICISTAS", "text": "Contratados pela síndica para \"consertar o elevador\":\n1998: 3 pessoas. 2003: 4 pessoas. 2011: 5 pessoas. 2019: 4 pessoas.\nNenhum voltou para buscar o pagamento.\nEste ano: vocês."},
	{"title": "CARTA DO ZELADOR", "text": "Estou doente e a porta está sem maçaneta por dentro.\nOuvi marretas. Falei alto que ainda estava aqui.\nAcho que ninguém escuta quem mora atrás de um elevador."},
	{"title": "CARTÃO DE PONTO", "text": "Entrada 08:00. Saída: ---.\nEntrada 08:00. Saída: ---.\nEntrada 08:00. Saída: ---.\nTodos com o mesmo carimbo: \"serviço concluído\", escrito pela síndica."},
	{"title": "RECORTE DE JORNAL, 1998", "text": "MORADORES DESAPARECEM NO CENTRO\nSétimo sumiço no Edifício Santa Luzia. A síndica garante que são mudanças.\nTodos deixaram a porta aberta e as luzes acesas."},
	{"title": "BILHETE NA CAIXA DE FUSÍVEIS", "text": "Ela levou os fusíveis embora e disse que é melhor ninguém sair.\nDisse que o prédio inteiro é só um quarto que ele nunca deixou.\n\n- o novo zelador"},
	{"title": "SOBRE A ESCADA", "text": "Mandei lacrar a escada com tijolos no primeiro dia.\nNão foi para ninguém entrar. Foi para ele não descer.\nO elevador só sobe porque eu deixo.\n\n- Celina"},
	{"title": "PÁGINA ARRANCADA DO DIÁRIO DA SÍNDICA", "text": "Eu sou filha do homem que mandou fechar a parede.\nSe alguém olha por mim, ele me esquece por um tempo.\nPreciso de gente que saiba mexer com eletricidade. Gente que ninguém procura."},
	{"title": "FITA NA SECRETÁRIA ELETRÔNICA", "text": "\"Fui a primeira. Olhei para ele e ele me escolheu.\nEu só sobrevivi porque outro olhou no meu lugar. Depois outro. Depois outro.\nChamei vocês com a ordem de serviço. Eu precisava de gente nova.\nEu já sei quem olha em seguida: {nome}.\""},
]

## Pichações nas paredes (vermelho escuro, pistas e arrepios). Cada andar tem as suas.
const GRAFFITI := [
	["ELE SÓ QUER SER VISTO", "NÃO BATA DE VOLTA", "000", "OTÁVIO ESTÁ AQUI", "O ELEVADOR SÓ SOBE", "1979", "CELINA MENTE", "5 FUSÍVEIS, 5 MORADORES"],
	["ELE JÁ SUBIU", "DEIXE A PORTA ABERTA", "ELE CONTA OS ELETRICISTAS", "FALTA UM", "NINGUÉM DESCE", "A SÍNDICA ESTAVA AQUI", "BATEU TRÊS VEZES", "SÓ O ELEVADOR SOBE"],
	["OTÁVIO", "A PAREDE NOVA É A MAIS VELHA", "ELE NÃO ESTÁ PRESO", "É O ÚLTIMO ANDAR", "A MARCA PASSA", "ELE QUER SER VISTO", "NÃO FOI ACIDENTE", "ATRÁS DO ELEVADOR", "CELINA PRECISA DE VOCÊS", "QUEM OLHA FICA"],
	["A ÁGUA LEMBRA", "NÃO ABRA A CAIXA", "ELE BEBE DAQUI", "OLHE O PONTEIRO", "NINGUÉM SOZINHO", "SUBIU PELO CANO"],
	["BATA UM DE CADA VEZ", "EU AINDA ESTAVA AQUI", "NÃO SOLTE", "ATRÁS DOS TIJOLOS", "OTÁVIO OUVIU", "SÓ MAIS UM"],
	["QUATRO OU NADA", "ALGUÉM SEMPRE LÊ", "O TELEFONE É DELE", "LIGUEM JUNTOS", "CELINA ESPERA", "A ÚLTIMA CHAMADA"],
]

const ALL_READ := "Você leu tudo. Agora você sabe o que ele quer: ser visto."

const SCRATCH_TEXT := "Dentro do armário, riscos na madeira, contando dias. Passam de mil. Os últimos são frescos."

const STAIR_TEXTS := [
	"Escada lacrada com tijolos. Alguém escreveu a giz: \"só o elevador sobe\".",
	"Mais tijolos. Do outro lado, alguém arranha a parede devagar.",
	"Os tijolos estão quentes. Do outro lado ouve-se uma respiração.",
	"Os tijolos suam água. Algo bate no cano, três vezes.",
	"Aqui os tijolos já estão soltos. Alguém tirou por dentro.",
	"A argamassa está fresca. Fecharam faz pouco.",
]

const END_WIN := "MUDANÇA CANCELADA\nO elevador desceu até a rua e o Inquilino ficou preso.\nPor enquanto."
const END_BAD := "O INQUILINO ENCONTROU UM PRÉDIO MAIOR\nAlguém entrou no elevador marcado.\nEle saiu junto com vocês."
const END_LOSE := "O INQUILINO ALUGOU TODOS VOCÊS\nO apartamento 000 agora tem moradores."


# --- Cenas (texto sobre tela preta; qualquer jogador pode pular) ---

const INTRO_LINES := [
	"Edifício Santa Luzia, 23h40.",
	"Vocês são eletricistas.",
	"Mais um serviço: ligar a energia e consertar o elevador de carga.",
	"A síndica pagou adiantado e não quis dizer o motivo.",
	"A porta do saguão fecha atrás de vocês.",
]

const RIDE_LINES := [
	["O elevador sobe devagar.", "Ninguém fala.", "No painel, o número muda sozinho: 2."],
	["O elevador sobe de novo.", "Alguém bate, do lado de fora, no ritmo do motor.", "3."],
	["O elevador não para onde devia.", "Ouve-se água correndo por cima da cabine.", "4."],
	["Tijolos raspam na porta durante a subida.", "Ninguém apertou o botão.", "5."],
	["Um telefone toca no poço do elevador.", "Último andar."],
]

## Fase 2 (possuído): a voz de Otávio misturada à do Senhorio. "%s" = nome do jogador.
const POSSESSED_TAUNTS := [
	"%s... eu vejo você.",
	"Não adianta correr, %s. Já estão mortos por dentro.",
	"Fiquem. Eu paguei adiantado, %s.",
	"%s, a minha filha está esperando.",
	"Quatro. Eu só preciso de quatro, %s.",
	"O Senhorio tem fome, %s.",
]

## Cena curta do pacto, no fim do 3º andar (só som e linhas, sem mostrar demais).
const PACT_LINES := [
	"As luzes caem, todas ao mesmo tempo.",
	"Atrás da parede nova, alguém bebe devagar.",
	"Uma segunda voz repete tudo o que a primeira diz.",
]

const ENDING_LINES := {
	"win": ["As portas do elevador se fecham.", "O motor sobe e depois desce, sozinho, até a rua.", "Atrás das paredes, alguém para de bater."],
	"bad": ["As portas abrem na rua.", "Todos respiram. Menos um.", "Algo muito antigo acaba de sair do prédio."],
	"lose": ["As luzes se apagam, uma por uma.", "Do outro lado da parede, alguém começa a contar:", "um... dois... três... quatro."],
}


static func note_text(chapter: int, player_name: String) -> String:
	var n: Dictionary = NOTES[clampi(chapter, 0, NOTES.size() - 1)]
	return "%s\n\n%s" % [n.title, String(n.text).replace("{nome}", player_name)]
