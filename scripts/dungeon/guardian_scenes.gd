class_name GuardianScenes
extends Node2D
## Le scene con i guardiani durante una spedizione: prima dello scontro (la telecamera scivola verso
## di loro e si parla) e dopo, quando sono battuti. Chi parla ma non è in squadra compare accanto al
## capo per il tempo della scena. La usa DungeonRun, che la tiene come figlio.

const TILE := FloorView.TILE
## Di quanto scende la telecamera durante le scene: il riquadro dei dialoghi copre la parte bassa.
const LOWER := Vector2(0, 18)

var _run: DungeonRun
var _dialogue: DialoguePanel
## Il guardiano della scena in corso (per il segno sopra chi parla).
var _guardian: FloorEnemies.MapEnemy
## Il guardiano appena battuto che deve ancora parlare, e il suo disegno sul piano.
var _beaten: FloorEnemies.MapEnemy
var _beaten_sprite: Sprite2D
## Chi è comparso solo per la scena in corso.
var _extras: Array[PlayerAvatar] = []


func _init(run: DungeonRun, dialogue: DialoguePanel) -> void:
	_run = run
	_dialogue = dialogue


## Nelle scene: la freccina e l'espressione sopra chi parla, guardiano o eroe.
func _process(_delta: float) -> void:
	var layer := _run.enemy_layer
	layer.speaker_at = _speaker_position()
	layer.speaker_expr = _dialogue.expression()
	layer.speaker_line_time = _dialogue.line_time()


func _speaker_position() -> Vector2:
	var speaker := _dialogue.speaker()
	if speaker == "" or _guardian == null:
		return Vector2.INF
	var head := Vector2(0, -16)
	if speaker == String(GameData.combatants()["enemies"][_guardian.kind]["name"]):
		return _center(_guardian.cell) + head
	var heroes: Dictionary = GameData.combatants()["heroes"]
	for id in heroes:
		if String(heroes[id]["name"]) != speaker:
			continue
		for a in _run.party_avatars() + _extras:
			if a.visible and a.sheet != null and a.sheet.resource_path == heroes[id]["sprite"]:
				return a.position + head
	for kind in _guardian.guardian.get("scorta", []):
		var guard: Dictionary = GameData.combatants()["enemies"][kind]
		for a in _extras:
			if String(guard["name"]) == speaker and a.sheet.resource_path == guard["sprite"]:
				return a.position + head
	return Vector2.INF


## Prima di un guardiano: la telecamera scivola verso di lui, si parla, poi torna sulla squadra.
func meet(guardian: FloorEnemies.MapEnemy) -> void:
	var lines := GameState.boss_scene_lines(guardian.guardian)
	if lines.is_empty():
		return
	_guardian = guardian
	await _look_at_guardian()
	await _play(lines)
	await _look_back()


## Il guardiano è caduto: vero se deve ancora dire la sua (allora resta in piedi, stordito, finché
## non comincia `farewell`).
func fallen(guardian: FloorEnemies.MapEnemy) -> bool:
	if not GameState.boss_will_speak(guardian.guardian):
		return false
	_beaten = guardian
	_beaten_sprite = Sprite2D.new()
	_beaten_sprite.texture = load(String(GameData.combatants()["enemies"][guardian.kind]["sprite"]))
	_beaten_sprite.region_enabled = true
	_beaten_sprite.region_rect = Rect2(0, 0, TILE, TILE)
	_beaten_sprite.position = _center(guardian.cell) + Vector2(0, -2)
	add_child(_beaten_sprite)
	return true


## Le battute dopo lo scontro, la prima volta che si batte un guardiano; poi lui se ne va.
func farewell() -> void:
	if _beaten == null:
		return
	_guardian = _beaten
	_beaten = null
	await get_tree().create_timer(0.7).timeout
	await _look_at_guardian()
	await _play(GameState.boss_farewell(_guardian.guardian))
	_fade_out(_beaten_sprite, 0.5)
	_beaten_sprite = null
	await _look_back()


func waiting() -> bool:
	return _beaten != null


func _play(lines: Array) -> void:
	_call_extras(lines)
	_dialogue.play(lines)
	if _run.autoplay_battles:
		while _dialogue.visible:
			await get_tree().create_timer(0.9).timeout
			_dialogue.next()
	else:
		await _dialogue.finished
	for a in _extras:
		_fade_out(a, 0.3)
	_extras = []


## Gli eroi del gruppo che parlano in `lines` ma sono rimasti al villaggio: hanno seguito la squadra
## di nascosto, certe cose vogliono dirle di persona. Compaiono sulle caselle libere vicine.
## La scorta del guardiano, se ha qualcosa da dire (la squadra di Ovolo), sta accanto a lui, dove poi combatte.
func _call_extras(lines: Array) -> void:
	var heroes: Dictionary = GameData.combatants()["heroes"]
	var spots := _run.free_cells_around(_run.cell)
	for id in GameState.recruited:
		if id in GameState.party_ids() or spots.is_empty():
			continue
		if not lines.any(func(line: Array) -> bool: return line[0] == heroes[id]["name"]):
			continue
		_add_extra(String(heroes[id]["sprite"]), spots.pop_front(), _run.player.facing)
	var guards: Array = _guardian.guardian.get("scorta", []).map(func(kind: String) -> Dictionary: return GameData.combatants()["enemies"][kind])
	if not guards.any(func(guard: Dictionary) -> bool: return lines.any(func(line: Array) -> bool: return Lang.t(line[0]) == guard["name"])):
		return
	var beside := _run.free_cells_around(_guardian.cell)
	for guard in guards:
		if not beside.is_empty():
			_add_extra(String(guard["sprite"]), beside.pop_front(), -_run.player.facing)


func _add_extra(sheet: String, at: Vector2i, facing: Vector2i) -> void:
	var a := PlayerAvatar.new()
	a.sheet = load(sheet)
	a.position = _center(at)
	a.modulate.a = 0.0
	a.face(facing)
	add_child(a)
	create_tween().tween_property(a, "modulate:a", 1.0, 0.3)
	_extras.append(a)


## La telecamera a metà strada tra la squadra e il guardiano, che si vede anche se è al buio.
func _look_at_guardian() -> void:
	_run.minimap.visible = false
	_run.look_around(_guardian.cell)
	_run.player.face(_guardian.cell - _run.cell)
	await _pan(((_center(_guardian.cell) - _center(_run.cell)) / 2.0).round() + LOWER, 0.45)


func _look_back() -> void:
	await _pan(Vector2.ZERO, 0.3)
	_run.minimap.visible = true
	_run.look_around()


func _pan(offset: Vector2, seconds: float) -> void:
	var tween := create_tween()
	tween.tween_property(_run.camera, "offset", offset, seconds).set_trans(Tween.TRANS_SINE)
	await tween.finished


func _fade_out(node: Node2D, seconds: float) -> void:
	var tween := create_tween()
	tween.tween_property(node, "modulate:a", 0.0, seconds)
	tween.tween_callback(node.queue_free)


func _center(c: Vector2i) -> Vector2:
	return Vector2(c * TILE) + Vector2(TILE, TILE) / 2.0
