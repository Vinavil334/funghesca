class_name Traits
extends RefCounted
## I tratti: piccole regole in più che un eroe porta negli scontri. Arrivano da quattro posti e si
## sommano: equipaggiamento (Equipment), anelli di crescita del corpo (Progression.BODY), nodi del
## Micelio (data/miceli.json) e legami tra compagni (Bonds). Sono sempre {nome: numero}; li applica
## BattleState. Qui ci sono i nomi e la frase corta con cui i pannelli li descrivono.

const TEXTS := {
	"rigenera": "+%d PV a turno",
	"linfa_turno": "+%d linfa a turno",
	"linfa_inizio": "+%d linfa a inizio scontro",
	"spore_inizio": "+%d spore a inizio scontro",
	"veleno_dimezzato": "veleno e fuoco a metà",
	"spine": "spine %d",
	"rapido_inizio": "primo turno subito",
	"riparo_inizio": "al riparo a inizio scontro",
	"resiste": "una volta resta in piedi",
	"apertura": "primo colpo +%d%%",
	"furia": "ferito colpisce +%d%%",
	"durata": "i suoi effetti durano %d turno in più",
	"risparmio": "abilità: -%d linfa",
	"cura_piu": "cure +%d%%",
	"cura_scudo": "chi cura ha Scorza +%d",
	"aiuto_svelto": "aiuti più svelti del %d%%",
	"assorbe": "%d%% del danno in PV",
	"contagio": "veleno e fuoco si propagano",
	"attacco_veleno": "Attacca avvelena",
	"attacco_brucia": "Attacca brucia",
	"attacco_ritardo": "Attacca rallenta",
	"attacco_linfa": "Attacca: +%d linfa",
	"contro_veleno": "+%d%% su chi è avvelenato",
	"contro_brucia": "+%d%% su chi brucia",
	"contro_lento": "+%d%% su chi è rallentato",
	"contro_molle": "+%d%% su chi ha meno Scorza",
	"linfa_su_ko": "nemico battuto: +%d linfa",
	"spore_su_ko": "nemico battuto: +%d spore",
	"ko_cura": "nemico battuto: +%d PV a tutti",
}


## Somma i tratti `more` dentro `into`.
static func add(into: Dictionary, more: Dictionary) -> void:
	for name in more:
		into[name] = int(into.get(name, 0)) + int(more[name])


static func describe(name: String, value: int) -> String:
	var text := Lang.t(String(TEXTS.get(name, name)))
	return text % value if text.contains("%d") else text.replace("%%", "%")


## Statistiche e tratti in una riga: "Forza +3 · Ifa -1 · +2 PV a turno".
static func line(bonus: Dictionary, traits: Dictionary) -> String:
	var parts: Array[String] = []
	for stat in Progression.STATS:
		var v := int(bonus.get(stat, 0))
		if v != 0:
			parts.append("%s %s%d" % [Lang.t(Progression.STAT_NAMES[stat]), "+" if v > 0 else "", v])
	for name in traits:
		parts.append(describe(name, int(traits[name])))
	return " · ".join(parts)
