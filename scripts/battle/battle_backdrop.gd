class_name BattleBackdrop
extends RefCounted
## Lo sfondo della battaglia classica: la scena del terreno (art/battle/<terreno>.png, da
## tools/battle_sprites.py), quello che ci si muove dentro (lucciole, foglie, neve, spruzzi...) e il
## primo piano negli angoli, che passa davanti a chi combatte.
##
## Un foglio ha due quadri affiancati grandi SIZE, sfondo e primo piano, disegnati a scala 2 come la
## mappa, da sotto la linea dei turni fino al pannello dei comandi.

const DEFAULT := "lettiera"
const SIZE := Vector2(320, 117)
const SCALE := 2
const TOP := 48.0
## Dove si muovono le cose sospese: dalla linea dei turni ai piedi di chi combatte.
const AIR := Rect2(0, 48, 640, 176)

## Cosa c'è nell'aria di ogni terreno: colori, quante, velocità di caduta (pixel al secondo), quanto
## ondeggiano, `luce` = un alone che pulsa, `lato` = quanto sono grandi.
const AIRS := {
	"lettiera": {"colori": [Palette.LUCCIOLA], "quante": 12, "luce": true},
	"prato": {"colori": [Palette.PANNA, Palette.LICHENE], "quante": 14, "vento": Vector2(9, 3), "onda": 7.0},
	"ceppo": {"colori": [Palette.MIELE, Palette.NOCCIOLA], "quante": 18, "vento": Vector2(0, 5), "onda": 4.0},
	"grotta": {"colori": [Palette.LUCCIOLA, Palette.MIELE], "quante": 18, "luce": true},
	"ruscello": {"colori": [Palette.RUGIADA, Palette.LICHENE], "quante": 14, "vento": Vector2(3, -5), "onda": 5.0},
	"orto": {"colori": [Palette.LUCCIOLA, Palette.MIELE], "quante": 9, "luce": true},
	"torbiera": {"colori": [Palette.GERMOGLIO], "quante": 9, "luce": true},
	"radici": {"colori": [Palette.CORTECCIA, Palette.NOCCIOLA], "quante": 14, "vento": Vector2(0, 14), "onda": 1.0},
	"faggio": {"colori": [Palette.MIELE_SCURO, Palette.AMBRA, Palette.ROSA_CANINA], "quante": 12, "vento": Vector2(-10, 20), "onda": 16.0, "lato": 4},
	"conca": {"colori": [Palette.PANNA, Palette.AVENA], "quante": 34, "vento": Vector2(-6, 18), "onda": 8.0},
	"lacci": {"colori": [Palette.GERMOGLIO, Palette.FELCE], "quante": 14, "vento": Vector2(0, -6), "onda": 5.0, "luce": true},
}

var terrain: String
## Le cose nell'aria: {pos, phase, color}.
var motes: Array[Dictionary] = []
var _texture: Texture2D
var _air: Dictionary
var _time := 0.0


func _init(which := DEFAULT) -> void:
	terrain = which if AIRS.has(which) else DEFAULT
	_air = AIRS[terrain]
	_texture = load(path_of(terrain))
	var rng := RandomNumberGenerator.new() # solo grafica, sempre uguale
	rng.seed = 12345
	for i in int(_air["quante"]):
		var at := Vector2(rng.randf_range(AIR.position.x, AIR.end.x), rng.randf_range(AIR.position.y, AIR.end.y))
		motes.append({"pos": at, "phase": rng.randf() * TAU, "color": _air["colori"][i % _air["colori"].size()]})


static func path_of(which: String) -> String:
	return "res://art/battle/%s.png" % which


func advance(delta: float) -> void:
	_time += delta
	var wind: Vector2 = _air.get("vento", Vector2.ZERO)
	var sway: float = _air.get("onda", 8.0)
	for m in motes:
		var drift := Vector2(sin(_time * 0.7 + m["phase"]) * sway, cos(_time * 0.5 + m["phase"]) * sway * 0.6)
		var at: Vector2 = m["pos"] + (wind + drift) * delta
		# chi esce da un lato rientra dall'altro
		m["pos"] = AIR.position + (at - AIR.position).posmodv(AIR.size)


func draw_back(on: CanvasItem) -> void:
	_draw_half(on, 0)
	var side: int = _air.get("lato", 2)
	for m in motes:
		# sulla griglia dei pixel dello sfondo
		var at: Vector2 = (m["pos"] / SCALE).floor() * SCALE
		var color: Color = m["color"]
		if _air.get("luce", false):
			var halo := color
			halo.a = 0.18 + 0.12 * sin(_time * 3.0 + m["phase"])
			on.draw_rect(Rect2(at - Vector2(2, 2), Vector2(6, 6)), halo)
		on.draw_rect(Rect2(at, Vector2(side, 2)), color)
		if side > 2: # una foglia: due pixel che si girano cadendo
			var turned := sin(_time * 2.0 + m["phase"]) > 0.0
			on.draw_rect(Rect2(at + Vector2(2 if turned else 0, 2), Vector2(2, 2)), color)


func draw_front(on: CanvasItem) -> void:
	_draw_half(on, 1)


func _draw_half(on: CanvasItem, which: int) -> void:
	on.draw_texture_rect_region(_texture, Rect2(Vector2(0, TOP), SIZE * SCALE), Rect2(Vector2(SIZE.x * which, 0), SIZE))
