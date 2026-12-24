class_name PartyTalk
extends Node
## Quello che la squadra dice mentre si gioca, nei fumetti: le battute sul piano appena raggiunto, le
## chiacchierate in cammino (Chatter) e il primo piano guidato, con Porcino che spiega e i tasti sul
## bigliettino (Tutorial). La usa DungeonRun, che la tiene come figlio.

## Pausa tra la battuta sull'atmosfera del piano e l'inizio di una chiacchierata.
const CHAT_AFTER_NOTICE := 6.0
## Pausa tra un passo del tutorial e una lezione sulla crescita (secondi).
const LESSON_PAUSE := 6.0

## Fumetti sopra la testa: li usa anche Gambasecca.
var bubbles := SpeechBubbles.new()
var note := TutorialNote.new()
var tutorial := Tutorial.new(GameData.tutorial(), GameState.tutorial_seen)
## Qualcosa da dire subito ha interrotto la chiacchierata in corso.
var _hushed := false
## Le regole dei guardiani già spiegate in questa spedizione (warn).
var _warned := {}
## Secondi dall'ultimo passo del tutorial.
var _since_step := 0.0
var _run: DungeonRun


func _init(run: DungeonRun) -> void:
	_run = run


func _process(delta: float) -> void:
	_since_step += delta


## Con un pannello aperto o durante un dialogo i fumetti tacciono; `avoid` = da non coprire.
func update(muted: bool, avoid: Rect2) -> void:
	bubbles.muted = muted
	bubbles.avoid = avoid
	note.muted = muted


## Appena arrivati: qualcuno nota l'atmosfera del piano (o il gelo, la prima volta), poi a volte la
## squadra scambia due chiacchiere camminando.
func arrive(teaching: bool) -> void:
	var here := _run.level
	await get_tree().create_timer(5.0 if teaching else 1.2).timeout
	if _run.level != here:
		return
	var notice: Array = _run.events.mood_info().get("voci", [])
	if notice.is_empty() and _run.field != null and _run.field.cold and GameState.floor_number == 1:
		notice = GameData.events()["gelo"]["arrivo"]
	if not notice.is_empty():
		say(notice)
	if teaching or GameState.in_endless() or GameState.is_last_floor():
		return
	if not notice.is_empty():
		await get_tree().create_timer(CHAT_AFTER_NOTICE).timeout
	_chat(here)


## Una chiacchierata, una battuta alla volta nei fumetti. Se comincia uno scontro o si cambia piano
## si interrompe; vale come sentita solo se è arrivata in fondo.
func _chat(here: DungeonFloor) -> void:
	var talk := Chatter.pick(Chatter.available(GameState.dungeon_id, GameState.party_ids(), GameState.chats_heard, GameState.condition_met),
			hash([GameState.floor_seed(), "chiacchiere"]))
	if talk.is_empty():
		return
	_hushed = false
	for line in talk["battute"]:
		while bubbles.muted and _run.level == here:
			await get_tree().create_timer(0.5).timeout
		if _run.level != here or _hushed or (_run.field != null and _run.field.hot()):
			return
		var who := _avatar_of(String(line[0]))
		bubbles.say(String(line[1]), who if who != null else _run.player)
		await get_tree().create_timer(SpeechBubbles.life_of(Lang.t(String(line[1]))) - 0.4).timeout
	GameState.chats_heard[talk["id"]] = true


## Il tutorial è acceso, e ci sono ancora passi da vedere?
func _teaching() -> bool:
	return Tutorial.active(GameState.tutorial_seen, GameState.completed, GameState.in_endless()) and not tutorial.finished()


## Succede qualcosa che il primo piano guidato spiega: se tocca a un passo, Porcino lo dice e il
## bigliettino mostra i tasti. Vero se è partito un passo.
func teach(trigger: String, flags := {}) -> bool:
	if not _teaching():
		return false
	var step := tutorial.fire(trigger, flags)
	if step.is_empty():
		return false
	_since_step = 0.0
	if step.get("lezione", false):
		interrupt(step["voci"])
	else:
		say(step.get("voci", []))
	note.show_keys(step.get("tasti", []))
	return true


## Un passo senza nemici attorno: se qualcuno è cresciuto (o è spuntato un legame) e nessuno sta
## parlando, è il momento di spiegarlo.
func stroll() -> void:
	if _since_step >= LESSON_PAUSE and bubbles.bubbles.is_empty() and tutorial.waiting("cammino"):
		teach("cammino", GameState.growth_flags())


## Piano nuovo. Vero se comincia il primo piano guidato, che insegna gli scontri sulla mappa.
func teach_arrival() -> bool:
	tutorial.new_floor()
	if Options.battle_mode != Options.FIELD or not _teaching() or GameState.tutorial_seen.has("arrivo"):
		return false
	teach_later("arrivo", 0.8)
	return true


func teach_later(trigger: String, delay: float) -> void:
	await get_tree().create_timer(delay).timeout
	teach(trigger)


## Come say, ma viene prima di tutto: la chiacchierata si ferma e gli altri fumetti spariscono.
func interrupt(lines: Array) -> void:
	if not lines.is_empty():
		_hushed = true
		bubbles.clear()
		say(lines)


## Qualcuno capisce come combatte un guardiano ("muffa", "radici", "bolle") e lo dice, una volta sola.
func warn(what: String) -> void:
	if not _warned.has(what):
		_warned[what] = true
		interrupt(GameData.events()["guardiani"].get(what, []))


## Una battuta da un elenco di [eroe, testo]: la dice in un fumetto il primo eroe dell'elenco che
## è in squadra.
func say(lines: Array) -> void:
	var line := FloorEvents.voice(lines, GameState.party_ids())
	if line.is_empty():
		return
	var who := _avatar_of(String(line[0]))
	bubbles.say(String(line[1]), who if who != null else _run.player)


## Il nodo sulla mappa di un eroe della squadra (dallo sprite), o null.
func _avatar_of(hero_id: String) -> PlayerAvatar:
	var sprite := String(GameData.combatants()["heroes"][hero_id]["sprite"])
	for a in _run.party_avatars():
		if a.visible and a.sheet != null and a.sheet.resource_path == sprite:
			return a
	return null
