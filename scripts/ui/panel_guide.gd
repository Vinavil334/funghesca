class_name PanelGuide
extends Control
## Il biglietto con cui Porcino spiega un pannello la prima volta che serve: il corpo nella squadra e
## all'Anello, fili e legami nel Micelio. Stessi passi del primo piano guidato (Tutorial,
## data/tutorial.json), stesso ritratto e stessi tasti: resta finché non si fa quello che dice, o
## finché il pannello lo toglie (close). Non ferma niente: i comandi del pannello funzionano sempre.

const TEXT := 11
const LINE := 14

## Lo spazio che il pannello gli lascia: il biglietto è alto quanto serve, appoggiato in fondo.
var _rect: Rect2
var _step := {}
var _line: Array = []
var _tutorial: Tutorial
var _time := 0.0


func _init(rect: Rect2) -> void:
	_rect = rect
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Il pannello si è appena aperto: `trigger` e condizioni come in Tutorial.fire.
func open(trigger: String, flags := {}) -> void:
	close()
	_tutorial = null
	if Tutorial.active(GameState.tutorial_seen, GameState.completed, GameState.in_endless()):
		_tutorial = Tutorial.new(GameData.tutorial(), GameState.tutorial_seen)
		happen(trigger, flags)


func close() -> void:
	_step = {}
	queue_redraw()


## Succede qualcosa nel pannello: se tocca a un passo, il biglietto cambia.
func happen(trigger: String, flags := {}) -> void:
	if _tutorial == null or not _tutorial.waiting(trigger):
		return
	var step := _tutorial.fire(trigger, GameState.growth_flags().merged(flags, true))
	if step.is_empty():
		return
	_step = step
	_line = FloorEvents.voice(step["voci"], GameState.party_ids())
	_time = 0.0
	queue_redraw()


## Nutre una statistica di `hero` (uno di `heroes`) e spiega quello che succede. Falso se non bastano
## i Nutrienti.
func feed(heroes: Array, hero: String, stat: String) -> bool:
	var progress := GameState.hero_progress(hero)
	var part := Progression.part_of(stat)
	var before := Progression.rings(progress, part)
	if not Progression.spend_point(progress, stat):
		return false
	var others := heroes.filter(func(id: String) -> bool: return id != hero and Progression.can_feed(GameState.hero_progress(id)))
	happen("nutri", {"anello_nuovo": Progression.rings(progress, part) > before,
			"altri_affamati": not Progression.can_feed(progress) and not others.is_empty()})
	if step_id() == "corpo" and not Progression.can_feed(progress):
		close()
	return true


func step_id() -> String:
	return String(_step.get("id", ""))


## Vero se il biglietto si vede e copre `point`.
func covers(point: Vector2) -> bool:
	return not _step.is_empty() and _paper().grow(8).has_point(point)


func _process(delta: float) -> void:
	if not _step.is_empty() and is_visible_in_tree():
		_time += delta
		queue_redraw()


func _lines() -> PackedStringArray:
	return UiFont.wrap_lines(Lang.t(String(_line[1])), _rect.size.x - 72, TEXT)


## Il foglio: le righe del testo, i tasti se ci sono, e almeno il ritratto.
func _paper() -> Rect2:
	var h := maxf(66.0, 16.0 + _lines().size() * LINE + (24.0 if not _step["tasti"].is_empty() else 0.0))
	return Rect2(_rect.position.x, _rect.end.y - h, _rect.size.x, h)


func _draw() -> void:
	if _step.is_empty() or _line.is_empty():
		return
	var r := _paper()
	r.position.y += roundf(pow(1.0 - clampf(_time / 0.2, 0.0, 1.0), 2.0) * 10.0)
	UiDraw.paper(self, r)
	UiDraw.pin(self, r.position + Vector2(r.size.x / 2.0, 3), Palette.MIELE_SCURO)
	# il ritratto a scala 2, che saltella appena
	var hero: Dictionary = GameData.combatants()["heroes"][_line[0]]
	var bob := roundf(absf(sin(_time * 3.0)))
	draw_texture_rect_region(load(String(hero["sprite"])), Rect2(r.position + Vector2(6, 10 - bob), Vector2(48, 48)), Rect2(0, 0, 24, 24))
	var x := r.position.x + 60
	var y := r.position.y + 19
	for line in _lines():
		UiFont.draw(self, Vector2(x, y), line, TEXT, Palette.HUMUS)
		y += LINE
	var kx := x
	for pair in _step["tasti"]:
		kx += UiDraw.key_cap(self, Vector2(kx, r.end.y - 9), TutorialNote.key_label(String(pair[0])), 10) + 4
		UiFont.draw(self, Vector2(kx, r.end.y - 8), String(pair[1]), 10, Palette.AMANITA_SCURA)
		kx += UiFont.width(String(pair[1]), 10) + 10
