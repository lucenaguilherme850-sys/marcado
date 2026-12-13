extends RefCounted
## A história do prédio. Os bilhetes são lidos na ordem em que cada jogador os encontra,
## então o mistério se revela aos poucos. {nome} vira o nome de um jogador da partida.

const AD_TITLE := "CLASSIFICADOS"
const AD_TEXT := "PRECISA-SE de eletricistas para consertar o elevador de carga.\nEdifício Santa Luzia, centro. Pagamento em dinheiro, na hora.\nTratar com Dona Celina."

const NOTES := [
	{"title": "AVISO DA SÍNDICA", "text": "Condôminos: é PROIBIDO olhar para as paredes depois das 22h.\nQuem ouvir batidas não deve responder.\n\n- Celina, síndica"},
	{"title": "RECIBO DE ALUGUEL", "text": "Apartamento 000\nValor: o de sempre. Pago em dia, todo mês, desde 1979.\n\nO prédio não tem apartamento 000."},
	{"title": "DIÁRIO DE UMA CRIANÇA", "text": "O moço da parede não é mau. Ele só é sozinho.\nEle só quer que alguém olhe pra ele.\nMamãe disse pra eu não olhar. Mas eu olhei um pouquinho."},
	{"title": "PLANTA DO PRÉDIO", "text": "Atrás do elevador há um quartinho riscado a caneta vermelha.\nEscrito ao lado: \"OTÁVIO, zelador. Fechar com parede.\"\nNenhuma assinatura de conferência."},
	{"title": "CARTA DO ZELADOR", "text": "Estou doente e a porta está sem maçaneta por dentro.\nOuvi marretas. Falei alto que ainda estava aqui.\nAcho que ninguém escuta quem mora atrás de um elevador."},
	{"title": "BILHETE NA CAIXA DE FUSÍVEIS", "text": "Ela levou os fusíveis embora e disse que é melhor ninguém sair.\nDisse que o prédio inteiro é só um quarto que ele nunca deixou.\n\n- o novo zelador"},
	{"title": "RECORTE DE JORNAL, 1998", "text": "MORADORES DESAPARECEM NO CENTRO\nSétimo sumiço no Edifício Santa Luzia. A síndica garante que são mudanças.\nTodos deixaram a porta aberta e as luzes acesas."},
	{"title": "FITA NA SECRETÁRIA ELETRÔNICA", "text": "\"Fui a primeira. Olhei para ele e ele me escolheu.\nEu só sobrevivi porque outro olhou no meu lugar. Depois outro. Depois outro.\nChamei vocês com o anúncio. Eu precisava de gente nova.\nEu já sei quem olha em seguida: {nome}.\""},
]

const ALL_READ := "Você leu tudo. Agora você sabe o que ele quer: ser visto."

const SCRATCH_TEXT := "Dentro do armário, riscos na madeira, contando dias. Passam de mil. Os últimos são frescos."

const END_WIN := "MUDANÇA CANCELADA\nO elevador subiu e o Inquilino ficou preso.\nPor enquanto."
const END_BAD := "O INQUILINO ENCONTROU UM PRÉDIO MAIOR\nAlguém entrou no elevador marcado.\nEle saiu junto com vocês."
const END_LOSE := "O INQUILINO ALUGOU TODOS VOCÊS\nO apartamento 000 agora tem moradores."


static func note_text(chapter: int, player_name: String) -> String:
	var n: Dictionary = NOTES[clampi(chapter, 0, NOTES.size() - 1)]
	return "%s\n\n%s" % [n.title, String(n.text).replace("{nome}", player_name)]
