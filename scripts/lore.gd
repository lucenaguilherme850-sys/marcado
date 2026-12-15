extends RefCounted
## A história do prédio. Os bilhetes são lidos na ordem em que cada jogador os encontra,
## então o mistério se revela aos poucos. {nome} vira o nome de um jogador da partida.

const AD_TITLE := "ORDEM DE SERVIÇO"
const AD_TEXT := "Edifício Santa Luzia, centro. Elevador de carga parado, falta de energia.\nPagamento adiantado, em dinheiro, no envelope. O resto, ao final.\nQuem precisar, a voz atende o telefone.\n\nVocês são eletricistas. É só mais um serviço.\nDesta vez, não."

const INTRO := "Só mais um serviço de eletricista: ligar a energia e consertar o elevador.\nMas o prédio não está vazio. Achem os 5 fusíveis."

const FLOOR_INTRO := [
	INTRO,
	"2º ANDAR. O elevador subiu e parou. Aqui o quadro de força está desligado: achem os 4 disjuntores.",
	"ÚLTIMO ANDAR. Atrás do elevador há uma parede nova, mais clara que as outras. Achem os 3 fusíveis-mestres.",
]

const NOTES := [
	{"title": "ORDEM DE SERVIÇO", "text": "Serviço: religar a energia do Edifício Santa Luzia e consertar o elevador de carga.\nLevar lanterna e fusíveis de reserva.\nO dinheiro adiantado está no envelope. Não precisa assinar nada.\n\n(sem assinatura)"},
	{"title": "AVISO AOS CONDÔMINOS", "text": "É PROIBIDO olhar para as paredes depois das 22h.\nQuem ouvir batidas não deve responder.\nO aluguel vence todo dia 5. Ninguém sabe a quem pagar.\n\n- A zeladoria"},
	{"title": "RECIBO DE ALUGUEL", "text": "Apartamento 000\nValor: o de sempre. Pago em dia, todo mês, desde 1979.\n\nO prédio não tem apartamento 000."},
	{"title": "DIÁRIO DE UMA CRIANÇA", "text": "O moço da parede não é mau. Ele só é sozinho.\nEle só quer que alguém olhe pra ele.\nO papai some atrás do elevador e volta com cheiro de vela.\nMamãe disse pra eu não olhar. Mas eu olhei um pouquinho."},
	{"title": "PLANTA DO PRÉDIO", "text": "Atrás do elevador há um quartinho riscado a caneta vermelha.\nEscrito ao lado: \"OTÁVIO, zelador. Fechar com parede.\"\nNenhuma assinatura de conferência."},
	{"title": "LISTA DE ELETRICISTAS", "text": "Chamados por envelope, sem assinatura, para \"consertar o elevador\":\n1998: 4 pessoas. 2003: 4 pessoas. 2011: 4 pessoas. 2019: 4 pessoas.\nSempre quatro. Nenhum voltou para buscar o resto do pagamento.\nEste ano: vocês."},
	{"title": "CARTA DO ZELADOR", "text": "Estou doente e a porta está sem maçaneta por dentro.\nOuvi marretas. Falei alto que ainda estava aqui.\nAcho que ninguém escuta quem mora atrás de um elevador."},
	{"title": "CARTÃO DE PONTO", "text": "Entrada 08:00. Saída: ---.\nEntrada 08:00. Saída: ---.\nEntrada 08:00. Saída: ---.\nTodos com o mesmo carimbo: \"serviço concluído\", na letra do zelador."},
	{"title": "RECORTE DE JORNAL, 1998", "text": "MORADORES DESAPARECEM NO CENTRO\nSétimo sumiço no Edifício Santa Luzia. A zeladoria garante que são mudanças.\nTodos deixaram a porta aberta e as luzes acesas."},
	{"title": "BILHETE NA CAIXA DE FUSÍVEIS", "text": "Alguém levou os fusíveis embora. Disse ao telefone que é melhor ninguém sair.\nDisse que o prédio inteiro é só um quarto de onde ele nunca saiu.\n\n- o zelador novo"},
	{"title": "SOBRE A ESCADA", "text": "Mandei emparedar o quartinho e lacrar a escada com tijolos no primeiro dia.\nNão foi para ninguém entrar. Foi para o ritual ficar onde começou.\nO elevador só sobe porque eu deixo.\n\n- Otávio"},
	{"title": "PÁGINA ARRANCADA DO CADERNO DE OTÁVIO", "text": "Quatro vezes tentei. Quatro pessoas a cada vez. Nenhuma foi o bastante.\nA luz do prédio é o altar. Sem eletricista, o circuito não fecha.\nPreciso de gente que saiba mexer com fiação. Gente que ninguém procura.\nMinha filha ainda mora aqui."},
	{"title": "FITA NA SECRETÁRIA ELETRÔNICA", "text": "\"Boa noite. Fui eu que deixei o envelope.\nEu só precisava de quatro que entendessem de eletricidade.\nO Senhorio cobra o aluguel, e eu estou devendo.\nJá sei quem olha em seguida: {nome}.\""},
]

## Pichações nas paredes (vermelho escuro, pistas e arrepios). Cada andar tem as suas.
const GRAFFITI := [
	["ELE SÓ QUER SER VISTO", "NÃO BATA DE VOLTA", "000", "OTÁVIO ESTÁ AQUI", "O ELEVADOR SÓ SOBE", "1979", "ELE MENTE", "4 PONTOS, 4 PESSOAS"],
	["ELE JÁ SUBIU", "DEIXE A PORTA ABERTA", "ELE CONTA OS ELETRICISTAS", "FALTA UM", "NINGUÉM DESCE", "O SENHORIO COBRA", "BATEU TRÊS VEZES", "SÓ O ELEVADOR SOBE"],
	["OTÁVIO", "A PAREDE NOVA É A MAIS VELHA", "ELE NÃO ESTÁ PRESO", "É O ÚLTIMO ANDAR", "A MARCA PASSA", "ELE QUER SER VISTO", "NÃO FOI ACIDENTE", "ATRÁS DO ELEVADOR", "ELE PRECISA DE QUATRO", "QUEM OLHA FICA"],
]

const ALL_READ := "Você leu tudo. Agora você sabe o que ele quer: ser visto."

const SCRATCH_TEXT := "Dentro do armário, riscos na madeira, contando dias. Passam de mil. Os últimos são frescos."

const STAIR_TEXTS := [
	"Escada lacrada com tijolos. Alguém escreveu a giz: \"só o elevador sobe\".",
	"Mais tijolos. Do outro lado, alguém arranha a parede devagar.",
	"Os tijolos estão quentes. Do outro lado ouve-se uma respiração.",
]

const END_WIN := "MUDANÇA CANCELADA\nO elevador desceu até a rua e o Inquilino ficou preso.\nPor enquanto."
const END_BAD := "O INQUILINO ENCONTROU UM PRÉDIO MAIOR\nAlguém entrou no elevador marcado.\nEle saiu junto com vocês."
const END_LOSE := "O INQUILINO ALUGOU TODOS VOCÊS\nO apartamento 000 agora tem moradores."


# --- Cenas (texto sobre tela preta; qualquer jogador pode pular) ---

const INTRO_LINES := [
	"Edifício Santa Luzia, 23h40.",
	"Vocês são eletricistas.",
	"Mais um serviço: ligar a energia e consertar o elevador de carga.",
	"O envelope veio com dinheiro adiantado e sem assinatura.",
	"A porta do saguão fecha atrás de vocês.",
]

const RIDE_LINES := [
	["O elevador sobe devagar.", "Ninguém fala.", "No painel, o número muda sozinho: 2."],
	["O elevador sobe de novo.", "Alguém bate, do lado de fora, no ritmo do motor.", "Último andar."],
]

const ENDING_LINES := {
	"win": ["As portas do elevador se fecham.", "O motor sobe e depois desce, sozinho, até a rua.", "Atrás das paredes, alguém para de bater."],
	"bad": ["As portas abrem na rua.", "Todos respiram. Menos um.", "Algo muito antigo acaba de sair do prédio."],
	"lose": ["As luzes se apagam, uma por uma.", "Do outro lado da parede, alguém começa a contar:", "um... dois... três... quatro."],
}


static func note_text(chapter: int, player_name: String) -> String:
	var n: Dictionary = NOTES[clampi(chapter, 0, NOTES.size() - 1)]
	return "%s\n\n%s" % [n.title, String(n.text).replace("{nome}", player_name)]
