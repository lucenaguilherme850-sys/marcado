extends SceneTree
## Copia as texturas escolhidas da Biblioteca 3D do PC (Desktop\Biblioteca 3D\Texturas) para
## assets/texturas/bib, em JPG de até 1024 px (leve para o repositório e para a placa de vídeo).
## Uso: Godot --headless --path . -s tools/import_biblioteca.gd
## Fotográficas = ambientCG (CC0). Imagens_do_jogo = geradas na conta do dono do projeto.

const SRC := "C:/Users/User/Desktop/Biblioteca 3D/Texturas/"
const OUT := "res://assets/texturas/bib/"
const FILES := {
	"reboco_cor": "Fotograficas/PaintedPlaster017/PaintedPlaster017_1K-JPG_Color.jpg",
	"reboco_normal": "Fotograficas/PaintedPlaster017/PaintedPlaster017_1K-JPG_NormalGL.jpg",
	"concreto_cor": "Fotograficas/Concrete048/Concrete048_1K-JPG_Color.jpg",
	"concreto_normal": "Fotograficas/Concrete048/Concrete048_1K-JPG_NormalGL.jpg",
	"granilite_cor": "Fotograficas/Terrazzo013/Terrazzo013_1K-JPG_Color.jpg",
	"granilite_normal": "Fotograficas/Terrazzo013/Terrazzo013_1K-JPG_NormalGL.jpg",
	"calcada_cor": "Fotograficas/PavingStones152/PavingStones152_1K-JPG_Color.jpg",
	"asfalto_cor": "Fotograficas/Road012A/Road012A_1K-JPG_Color.jpg",
	"metal_cor": "Fotograficas/Metal064/Metal064_1K-JPG_Color.jpg",
	"metal_normal": "Fotograficas/Metal064/Metal064_1K-JPG_NormalGL.jpg",
	"carpete_cor": "Fotograficas/Carpet016/Carpet016_1K-JPG_Color.jpg",
	"parede_creme": "Imagens_do_jogo/parede_creme.png",
	"barra_verde": "Imagens_do_jogo/barra_verde.png",
	"papel_parede": "Imagens_do_jogo/papel_parede.png",
	"piso_ceramica": "Imagens_do_jogo/piso_ceramica.png",
	"taco_madeira": "Imagens_do_jogo/taco_madeira.png",
	"granilite_portaria": "Imagens_do_jogo/granilite_portaria.png",
	"pastilha_fachada": "Imagens_do_jogo/pastilha_fachada.png",
	"azulejo_cozinha": "Imagens_do_jogo/azulejo_cozinha.png",
	"fundo_rua_chuva": "Imagens_do_jogo/fundo_rua_chuva.png",
	"quadro_avisos": "Imagens_do_jogo/quadro_avisos.png",
	"foto_familia": "Imagens_do_jogo/foto_familia.png",
	"placa_saida": "Imagens_do_jogo/placa_saida.png",
}


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	for name in FILES:
		var img := Image.load_from_file(SRC + FILES[name])
		if img == null or img.is_empty():
			print("FALTOU: ", FILES[name])
			continue
		var limit := 2048 if name == "fundo_rua_chuva" else 1024
		if img.get_width() > limit:
			img.resize(limit, int(img.get_height() * float(limit) / img.get_width()), Image.INTERPOLATE_LANCZOS)
		img.convert(Image.FORMAT_RGB8)
		img.save_jpg(ProjectSettings.globalize_path(OUT + name + ".jpg"), 0.88)
		print("ok ", name, " ", img.get_size())
	quit(0)
