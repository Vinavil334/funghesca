class_name GrowthDraw
extends RefCounted
## Pezzi disegnati in comune da chi mostra la crescita di un eroe: il corpo del fungo con le sue tre
## parti (Anello delle fate e squadra) e i nodi del Micelio con il loro segno (MicelioPanel).

const NODES_TEX := preload("res://art/ui/micelio_nodi.png")
const SIGNS_TEX := preload("res://art/ui/micelio_segni.png")
const GEAR_TEX := preload("res://art/items/gear.png")
const CELL := 34
const SIGN := 11
## Le righe di micelio_nodi.png dopo la prima (nodi chiusi): stesso ordine di COLORS in
## tools/micelio_sprites.py. L'ultima riga è il cuore.
const COLOR_ROWS := ["ROSA_CANINA", "FELCE", "MIELE", "CORTECCIA_CHIARA", "NOCCIOLA", "LICHENE", "MIELE_SCURO",
		"RUGIADA", "LUCCIOLA", "CORALLO", "BIGLIETTO", "LILLA_GRIGIO"]
const HEART_ROW := 13
const SIGN_NAMES := ["fendente", "colpi", "veleno", "spore", "fuoco", "terra", "scudo", "cura", "linfa", "fretta",
		"lento", "luce", "forza", "bersaglio", "corpo"]
const STAT_SIGNS := {"cappello": "scudo", "spora": "spore", "vigore": "corpo", "forza": "forza", "linfa": "linfa", "ifa": "fretta"}
const TRAIT_SIGNS := {"attacco_veleno": "veleno", "attacco_brucia": "fuoco", "attacco_ritardo": "lento", "attacco_linfa": "linfa",
		"linfa_su_ko": "linfa", "linfa_turno": "linfa", "contagio": "spore", "spine": "terra", "rigenera": "cura", "cura_scudo": "scudo",
		"cura_piu": "cura", "ko_cura": "cura", "assorbe": "cura", "aiuto_svelto": "fretta", "durata": "luce", "contro_lento": "luce",
		"furia": "forza", "riparo_inizio": "scudo", "resiste": "corpo"}


## Un cerchio a gradini, un pixel alla volta; `share` = quanta parte disegnare, da mezzogiorno in senso orario.
static func pixel_ring(ci: CanvasItem, center: Vector2, r: int, color: Color, share := 1.0, dot := 1) -> void:
	var seen := {}
	var steps := r * 8
	for k in int(steps * clampf(share, 0.0, 1.0)):
		var a := TAU * k / steps - PI / 2.0
		seen[((center + Vector2(cos(a), sin(a)) * r) / dot).round() * dot] = true
	for p in seen:
		ci.draw_rect(Rect2(p, Vector2(dot, dot)), color)


# --- nodi del Micelio ----------------------------------------------------------------------------

## Il segno di un nodo, da quello che fa.
static func sign_of(node: Dictionary) -> String:
	if Progression.is_passive(node):
		for name in node.get("tratti", {}):
			return String(TRAIT_SIGNS.get(name, "bersaglio"))
		var best := ""
		for stat in node["bonus"]:
			# il Vigore si conta a tre a tre, come nei Nutrienti
			if best == "" or float(node["bonus"][stat]) / Progression.POINT_VALUE[stat] > float(node["bonus"][best]) / Progression.POINT_VALUE[best]:
				best = stat
		return STAT_SIGNS[best]
	var action: Dictionary = GameData.actions()[String(node["id"])]
	var effects: Dictionary = action.get("effetti", {})
	if String(action.get("elemento", "")) == "fuoco":
		return "fuoco"
	if effects.has("veleno") or action.get("contro", {}).has("veleno"):
		return "veleno"
	if String(action.get("animazione", "")) == "terra":
		return "terra"
	if float(action.get("potenza", 0.0)) >= 0.5:
		if String(action.get("scala", "forza")) == "spora":
			return "spore"
		return "colpi" if int(action.get("colpi", 1)) > 1 else "fendente"
	for pair in [["esca", "bersaglio"], ["ritardo", "lento"], ["cura", "cura"], ["linfa_rec", "linfa"], ["ifa_su", "fretta"],
			["anticipo", "fretta"], ["forza_su", "forza"], ["difesa", "scudo"]]:
		if effects.has(pair[0]):
			return pair[1]
	return "spore"


static func sign_mark(ci: CanvasItem, center: Vector2, name: String, color: Color) -> void:
	var at := (center - Vector2(SIGN, SIGN) / 2.0).round()
	ci.draw_texture_rect_region(SIGNS_TEX, Rect2(at, Vector2(SIGN, SIGN)), Rect2(SIGN_NAMES.find(name) * SIGN, 0, SIGN, SIGN), color)


## Un nodo con il suo segno. `colors` = nomi della Palette: uno per i nodi di un filo, due per un
## intreccio (metà e metà), nessuno per il cuore. `open` = sbloccato, `ready` = si può sbloccare.
static func node(ci: CanvasItem, center: Vector2, data: Dictionary, colors: Array, open: bool, ready: bool) -> void:
	var at := (center - Vector2(CELL, CELL) / 2.0).round()
	var small := data.has("bonus") and not data.has("tratti")
	var col := 1 if small else 0
	var tint := Palette.LUCCIOLA
	if colors.is_empty():
		ci.draw_texture_rect_region(NODES_TEX, Rect2(at, Vector2(CELL, CELL)), Rect2(CELL if open else 0, HEART_ROW * CELL, CELL, CELL))
	elif not open:
		ci.draw_texture_rect_region(NODES_TEX, Rect2(at, Vector2(CELL, CELL)), Rect2(col * CELL, 0, CELL, CELL))
		tint = Palette.named(colors[0])
	else:
		var part := CELL / float(colors.size())
		for k in colors.size():
			var row: int = COLOR_ROWS.find(colors[k]) + 1
			ci.draw_texture_rect_region(NODES_TEX, Rect2(at + Vector2(part * k, 0), Vector2(part, CELL)), Rect2(col * CELL + part * k, row * CELL, part, CELL))
	var ink := Palette.PRUGNA_NOTTE if open else (tint if ready else Palette.PRUGNA_CHIARA.lerp(Palette.TOPINA, 0.35))
	sign_mark(ci, center, sign_of(data), ink)


# --- il corpo ------------------------------------------------------------------------------------

## I valori delle statistiche di un combattente, con lo stesso nome che hanno in Progression.
static func stat_values(c: Combatant) -> Dictionary:
	return {"cappello": c.cappello, "spora": c.spora, "vigore": c.max_hp, "forza": c.forza, "linfa": c.max_linfa, "ifa": c.ifa}


const BODY_ROW := 50
## Quanti pixel dello sprite (24) sono cappello: il resto è gambo.
const CAP_ROWS := 13

## Il fungo in grande a sinistra e accanto a ogni parte le sue due statistiche, gli anelli di crescita
## e il pezzo che indossa lì. `selected` = indice in Progression.STATS (-1 = nessuna).
static func body(ci: CanvasItem, at: Vector2, c: Combatant, progress: Dictionary, texture: Texture2D, selected: int, time: float) -> void:
	var values := stat_values(c)
	var chosen := "" if selected < 0 else String(Progression.part_of(Progression.STATS[selected])["id"])
	# il fungo: cappello e gambo dallo sprite, sotto l'erba le radici che crescono con gli anelli
	var figure := Rect2(at.x, at.y, 72, BODY_ROW * 3 - 6)
	var grass := at.y + 73
	ci.draw_rect(figure, Palette.INCHIOSTRO_PROFONDO)
	ci.draw_rect(Rect2(figure.position.x, grass, figure.size.x, figure.end.y - grass), Palette.HUMUS)
	for x in range(int(figure.position.x), int(figure.end.x), 3):
		ci.draw_rect(Rect2(x, grass - 1 - (x * 7) % 3, 2, 3 + (x * 7) % 3), Palette.MUSCHIO)
	ci.draw_rect(Rect2(figure.position.x, grass + 2, figure.size.x, 2), Palette.MUSCHIO_SCURO)
	_roots(ci, Vector2(at.x + 36, grass + 3), Progression.rings(progress, Progression.body_part("radici")), figure, chosen == "radici")
	var dim := Color.WHITE if chosen == "" else Color(0.72, 0.68, 0.74)
	var bob := roundf(sin(time * 3.0) * 0.5 + 0.5)
	ci.draw_texture_rect_region(texture, Rect2(at.x, at.y + 3 + bob, 72, CAP_ROWS * 3), Rect2(0, 0, 24, CAP_ROWS), Color.WHITE if chosen == "cappello" else dim)
	ci.draw_texture_rect_region(texture, Rect2(at.x, at.y + 3 + CAP_ROWS * 3, 72, (24 - CAP_ROWS) * 3), Rect2(0, CAP_ROWS, 24, 24 - CAP_ROWS), Color.WHITE if chosen == "gambo" else dim)
	ci.draw_rect(figure, Palette.CORTECCIA, false, 1.0)
	for p in Progression.BODY.size():
		var part: Dictionary = Progression.BODY[p]
		var y := at.y + p * BODY_ROW
		var x := at.x + 82
		if p > 0:
			for k in range(int(x), int(x) + 178, 4):
				ci.draw_rect(Rect2(k, y - 5, 2, 1), Palette.PRUGNA)
		UiFont.draw(ci, Vector2(x, y + 9), String(part["nome"]), 11, Palette.MIELE if part["id"] == chosen else Palette.TOPINA)
		_rings(ci, Vector2(x + 66, y + 5), progress, part)
		_worn(ci, Vector2(x + 156, y + 11), progress, Equipment.SLOTS[p])
		for k in 2:
			var stat := String(part["stats"][k])
			_stat_line(ci, Vector2(x, y + 13 + k * 16), stat, int(values[stat]), progress, selected >= 0 and Progression.STATS[selected] == stat, time)


static func _stat_line(ci: CanvasItem, at: Vector2, stat: String, value: int, progress: Dictionary, selected: bool, time: float) -> void:
	if selected:
		UiDraw.selection(ci, Rect2(at.x - 4, at.y, 156, 15), time)
	UiFont.draw(ci, at + Vector2(4, 12), String(Progression.STAT_NAMES[stat]), 12, Palette.AVENA)
	UiFont.draw(ci, at + Vector2(48, 12), str(value), 12, Palette.AVENA, HORIZONTAL_ALIGNMENT_RIGHT, 30)
	# i gradini: una tacca l'uno, STEP_WIDTH per fila; una fila piena si ricomincia sopra, di un colore più caldo
	var steps := int(progress.get("bonus", {}).get(stat, 0))
	var width := Progression.STEP_WIDTH
	var lap := steps / width
	var tones := [Palette.PRUGNA if not selected else Palette.INCHIOSTRO_PROFONDO, Palette.FELCE, Palette.GERMOGLIO, Palette.MIELE, Palette.LUCCIOLA, Palette.PANNA]
	for k in width:
		var tone: Color = tones[mini(lap + (1 if k < steps % width else 0), tones.size() - 1)]
		ci.draw_rect(Rect2(at.x + 86 + k * 3, at.y + 5, 2, 5), tone)
	# quanto costa il prossimo: una briciola per Nutriente
	var cost := Progression.next_cost(progress, stat)
	var rich := int(progress.get("nutrienti", 0)) >= cost
	for k in cost:
		ci.draw_rect(Rect2(at.x + 131 + k * 6, at.y + 6, 4, 4), Palette.PRUGNA_NOTTE)
		ci.draw_rect(Rect2(at.x + 131 + k * 6, at.y + 6, 3, 3), Palette.MIELE if rich else Palette.PRUGNA_CHIARA)


## Gli anelli di crescita di una parte: cerchietti che si riempiono, l'ultimo mostra quanto manca.
static func _rings(ci: CanvasItem, at: Vector2, progress: Dictionary, part: Dictionary) -> void:
	var have := Progression.rings(progress, part)
	var spent := Progression.fed(progress, part)
	for k in Progression.RINGS.size():
		var c := at + Vector2(k * 14, 0)
		pixel_ring(ci, c, 4, Palette.MIELE if k < have else Palette.PRUGNA_CHIARA)
		if k < have:
			ci.draw_rect(Rect2(c - Vector2(1, 1), Vector2(3, 3)), Palette.LUCCIOLA)
		elif k == have:
			var before: int = 0 if k == 0 else Progression.RINGS[k - 1]
			var need: int = Progression.RINGS[k]
			pixel_ring(ci, c, 4, Palette.MIELE_SCURO, float(spent - before) / (need - before))


static func _worn(ci: CanvasItem, at: Vector2, progress: Dictionary, slot: String) -> void:
	var box := Rect2(at, Vector2(26, 26))
	ci.draw_rect(box, Palette.INCHIOSTRO_PROFONDO)
	ci.draw_rect(box, Palette.PRUGNA, false, 1.0)
	var id := String(Equipment.worn(progress).get(slot, ""))
	if id != "":
		ci.draw_texture_rect_region(GEAR_TEX, Rect2(at + Vector2(1, 1), Vector2(24, 24)), Rect2(int(Equipment.piece(id)["icona"]) * 24, 0, 24, 24))


static func _roots(ci: CanvasItem, from: Vector2, rings: int, inside: Rect2, lit: bool) -> void:
	var color := Palette.AVENA if lit else Palette.CORTECCIA_CHIARA
	var depth := 14 + rings * 11
	for k in range(-2 - rings / 2, 3 + rings / 2):
		var p := from + Vector2(k * 2, 0)
		var length := depth - absi(k) * 4
		for s in length:
			p.y += 1
			if (s + k * 3) % 3 == 0:
				p.x += signi(k) if k != 0 else (1 if (s / 6) % 2 == 0 else -1)
			if inside.grow(-2).has_point(p):
				ci.draw_rect(Rect2(p.round(), Vector2(2 if s < length / 3 else 1, 1)), color)


## Le parole sotto il corpo per la statistica scelta: cosa fa, e cosa dà il prossimo anello.
static func stat_lines(progress: Dictionary, stat: String) -> Array[String]:
	var part := Progression.part_of(stat)
	var have := Progression.rings(progress, part)
	var lines: Array[String] = [Lang.t(String(Progression.STAT_TEXTS[stat]))]
	if have >= Progression.RINGS.size():
		lines.append(Lang.t("%s: tutti gli anelli sono cresciuti.") % Lang.t(String(part["nome"])))
	else:
		var ring: Dictionary = part["anelli"][have]
		lines.append(Lang.t("%s, tra %d Nutrienti: %s. %s") % [Lang.t(String(part["nome"])), Progression.RINGS[have] - Progression.fed(progress, part),
				Lang.t(String(ring["nome"])), Lang.t(String(ring["desc"]))])
	return lines
