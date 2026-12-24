class_name EndingScreen
extends Control
## Il finale: il germoglio cresce fino a diventare la nuova Quercia, un secolo in cinque quadri
## (data/storia.json, "finale"), con chi abita la Radura sotto i suoi rami; poi la parola Fine e
## due conti della partita. Invio passa al quadro dopo.

signal finished

const TILES := preload("res://art/dungeon/tiles.png")
const SPROUT := preload("res://art/village/germoglio.png")
const OAK := preload("res://art/village/quercia.png")
const KEEPSAKES := preload("res://art/village/accanto.png")
const ARMILLA := preload("res://art/characters/armilla.png")
## Da questo quadro in poi c'è abbastanza ombra perché Armilla venga a sedersi.
const SHADE_PAGE := 2
## Da questa età la Quercia ha invecchiato anche quello che le sta accanto.
const OLD_AGE := 1
const TILE := 24
## Un'età della Quercia nel foglio (tools/season_sprites.py).
const OAK_SIZE := Vector2(280, 200)
## Dove poggia il tronco.
const GROUND := Vector2(320, 262)
## Dissolvenza tra un quadro e l'altro, e tempo prima di accettare Invio (si fa in tempo a vedere).
const FADE := 0.7
const MIN_TIME := 0.8

var _pages: Array = []
var _page := 0
var _time := 0.0
var _page_time := 0.0
var _leaving := false
var _veil := 1.0
var _folk: Array[Texture2D] = []
## Cosa si è lasciato accanto al germoglio (colonna di KEEPSAKES, -1 = niente da disegnare).
var _keepsake := -1


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pages = GameData.story()["finale"]
	var heroes: Dictionary = GameData.combatants()["heroes"]
	for id in GameState.recruited:
		_folk.append(load(heroes[id]["sprite"]))
	for id in GameState.present_villagers():
		_folk.append(load(String(GameData.villagers()[id]["sprite"])))
	_folk.append(load("res://art/characters/morchella.png"))
	_keepsake = GameState.keepsake()


func _process(delta: float) -> void:
	_time += delta
	_page_time += delta
	if _leaving:
		_veil += delta / FADE
		if _veil >= 1.0:
			_leaving = false
			_page += 1
			_page_time = 0.0
			if _page > _pages.size():
				set_process(false)
				finished.emit()
				return
	else:
		_veil = maxf(0.0, _veil - delta / FADE)
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		return
	if event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel"):
		advance()
	get_viewport().set_input_as_handled()


## Passa al quadro dopo (o chiude, dall'ultimo).
func advance() -> void:
	if not _leaving and _page_time >= MIN_TIME:
		_leaving = true


func _draw() -> void:
	draw_rect(get_rect(), Palette.INCHIOSTRO_PROFONDO)
	var last := _page >= _pages.size()
	var shown := mini(_page, _pages.size() - 1)
	_draw_meadow(shown)
	_draw_tree(shown)
	_draw_keepsake(shown)
	_draw_armilla(shown)
	_draw_folk(shown)
	_draw_air(shown)
	if last:
		_draw_end()
	else:
		var page: Dictionary = _pages[shown]
		draw_rect(Rect2(0, 292, 640, 68), Palette.INCHIOSTRO_PROFONDO)
		draw_rect(Rect2(0, 292, 640, 1), Palette.CORTECCIA)
		UiFont.draw(self, Vector2(0, 312), page["titolo"], 16, Palette.MIELE, HORIZONTAL_ALIGNMENT_CENTER, 640)
		var lines := UiFont.wrap_lines(Lang.t(page_text(page)), 520, 13)
		for i in lines.size():
			UiFont.draw(self, Vector2(0, 330 + i * 16), lines[i], 13, Palette.AVENA, HORIZONTAL_ALIGNMENT_CENTER, 640)
	if _page_time > 2.5 and not _leaving:
		UiDraw.hints(self, Vector2(560, 20), [["Invio", "avanti"]], 10)
	var dark := Palette.INCHIOSTRO_PROFONDO
	dark.a = clampf(_veil, 0.0, 1.0)
	draw_rect(get_rect(), dark)


## Il testo di un quadro: la prima variante che vale per questa partita, o quello di sempre.
static func page_text(page: Dictionary) -> String:
	for v in page.get("varianti", []):
		if GameState.condition_met(String(v["quando"])):
			return String(v["testo"])
	return String(page["testo"])


## La panca e l'anello di funghi nuovi davanti all'albero, la lanterna di fianco: invecchiano con lui.
func _draw_keepsake(shown: int) -> void:
	if _keepsake < 0:
		return
	var old := int(_pages[shown]["eta"]) >= OLD_AGE
	var at := GROUND + (Vector2(-50, -36) if _keepsake == 1 else Vector2(-24, -20))
	draw_texture_rect_region(KEEPSAKES, Rect2(at, Vector2(48, 48)), Rect2(_keepsake * 48, 48 if old else 0, 48, 48))


## Armilla, se l'abbiamo invitata: aspetta che l'albero faccia ombra, poi si siede lì sotto.
func _draw_armilla(shown: int) -> void:
	if shown < SHADE_PAGE or not GameState.condition_met("scelta:armilla:radura"):
		return
	draw_texture_rect_region(ARMILLA, Rect2(GROUND + Vector2(20, -26), Vector2(TILE, TILE)), Rect2(0, 0, TILE, TILE))


## Il prato della Radura con il bosco dietro; d'inverno è sotto la neve.
func _draw_meadow(shown: int) -> void:
	var terrain := FloorView.village_terrain(_pages[shown]["stagione"] == "inverno")
	for y in range(0, 13):
		for x in 27:
			var c := Vector2i(x, y)
			var src := FloorView.floor_region(terrain, c)
			if y < 6:
				src = FloorView.wall_region(terrain, c)
			elif y == 6:
				src = FloorView.face_region(terrain, c)
			draw_texture_rect_region(TILES, Rect2(x * TILE, y * TILE - 12, TILE, TILE), src)
	# il bosco lontano resta in ombra, così la chioma si stacca
	for k in 7:
		var shade := Palette.INCHIOSTRO_PROFONDO
		shade.a = 0.62 - k * 0.05
		draw_rect(Rect2(0, k * TILE - 12, 640, TILE), shade)


func _draw_tree(shown: int) -> void:
	var age := int(_pages[shown]["eta"])
	var shadow := Palette.PRUGNA_NOTTE
	shadow.a = 0.35
	if age < 0:
		draw_texture_rect_region(SPROUT, Rect2(GROUND - Vector2(24, 44), Vector2(48, 48)), Rect2(96, 0, 48, 48))
		return
	var half: float = [10.0, 24.0, 54.0, 100.0][age]
	for k in 3:
		draw_rect(Rect2(GROUND.x - half + k * 6, GROUND.y - 5 + k * 3, (half - k * 6) * 2.0, 3), shadow)
	draw_texture_rect_region(OAK, Rect2(GROUND - Vector2(OAK_SIZE.x / 2.0, OAK_SIZE.y - 3), OAK_SIZE), Rect2(age * OAK_SIZE.x, 0, OAK_SIZE.x, OAK_SIZE.y))


## Chi abita la Radura, ai due lati dell'albero: ogni quadro ce n'è qualcuno in più.
func _draw_folk(shown: int) -> void:
	var shadow := Palette.PRUGNA_NOTTE
	shadow.a = 0.4
	var count := mini(_folk.size(), int(_pages[shown]["funghi"]))
	for i in count:
		var side := -1 if i % 2 == 0 else 1
		var step := i / 2
		var at := GROUND + Vector2(side * (46 + step * 27 + (i * 5) % 7), 8 - (step % 3) * 9)
		at.y -= absf(sin(_time * 2.0 + i * 1.3)) * 2.0 if (int(_time * 0.6) + i) % 4 == 0 else 0.0
		draw_rect(Rect2(at + Vector2(-8, 10), Vector2(16, 2)), shadow)
		# verso l'albero
		var row := 3 if side < 0 else 2
		draw_texture_rect_region(_folk[i], Rect2((at - Vector2(12, 14)).round(), Vector2(TILE, TILE)), Rect2(0, row * TILE, TILE, TILE))


## Petali, foglie o neve nell'aria, secondo la stagione del quadro.
func _draw_air(shown: int) -> void:
	var colors: Array[Color] = {"primavera": [Palette.ROSA_PALLIDO, Palette.PANNA] as Array[Color],
			"estate": [Palette.LUCCIOLA] as Array[Color],
			"autunno": [Palette.MIELE, Palette.RUGGINE, Palette.AMBRA] as Array[Color],
			"inverno": [Palette.PANNA] as Array[Color]}[String(_pages[shown]["stagione"])]
	var rising: bool = _pages[shown]["stagione"] == "estate"
	for i in 26:
		var y := fposmod(_time * (10.0 + i % 7) * (-1.0 if rising else 1.0) + i * 47.0, 290.0)
		var x := fposmod(i * 83.0 + sin(_time * 0.8 + i) * 16.0, 640.0)
		var c := colors[i % colors.size()]
		c.a = 0.85
		draw_rect(Rect2(Vector2(x, y).round(), Vector2(1 if rising else 2 + i % 2, 1 if rising else 2)), c)


func _draw_end() -> void:
	var r := Rect2(170, 292, 300, 60)
	draw_rect(Rect2(0, 292, 640, 68), Palette.INCHIOSTRO_PROFONDO)
	draw_rect(Rect2(0, 292, 640, 1), Palette.CORTECCIA)
	var size := 56
	var word := Lang.t("Fine")
	var pos := Vector2(roundf(320 - UiFont.width(word, size) / 2.0), 70)
	for d in [Vector2(-2, 0), Vector2(2, 0), Vector2(0, -2), Vector2(0, 2), Vector2(2, 3), Vector2(-2, 3), Vector2(0, 4)]:
		UiFont.draw(self, pos + d, word, size, Palette.PRUGNA_NOTTE)
	UiFont.draw(self, pos, word, size, Palette.MIELE)
	var beaten := 0
	for kind in GameState.bestiary:
		beaten += int(GameState.bestiary[kind]["sconfitti"])
	var letters := 0
	for id in GameState.missions:
		if Missions.delivered(GameState.missions, id):
			letters += 1
	var line := Lang.t("Amanita livello %d  ·  %d nemici sconfitti  ·  %d missioni del Micelio") % [int(GameState.hero_progress("amanita")["level"]), beaten, letters]
	UiFont.draw(self, Vector2(0, r.position.y + 22), line, 13, Palette.AVENA, HORIZONTAL_ALIGNMENT_CENTER, 640)
	UiFont.draw(self, Vector2(0, r.position.y + 44), "La Radura è ancora lì: il Nodo ha altre lettere, e il pozzo non ha fondo.", 12, Palette.LILLA_GRIGIO, HORIZONTAL_ALIGNMENT_CENTER, 640)
