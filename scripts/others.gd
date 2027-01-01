extends RefCounted
## The ones on the road that are not people. Each is an ordinary generated opponent
## with a few physical facts changed, and the fight rules do the rest. A kind sits in
## build.who.kind. Only the road brings them.
##
## To add a kind: a row here, a face in art.gd (FACES) and an event in tales.gd.
##   with: weapons it may carry   body: added to its ratings
##   pain, bleed: shares of what a person would suffer   brittle: harm from blunt blows
##   falls: ruined limbs that end it   slow: time for every move
##   tireless, eyeless, jointed: what the names say

const D = preload("res://scripts/data.gd")
const Nobody := {}
const KINDS := {
	"jointed": {"title": "Too Many Elbows", "names": ["Ladder", "Hinge", "Crookback", "Spindle"], "with": ["", "dagger", "sabre"],
		"text": "Arms that bend in too many places. Joint locks do nothing, and their blows are hard to parry.",
		"jointed": true, "body": {D.FLEXIBILITY: 30, D.STRENGTH: -8}},
	"hollow": {"title": "Nobody Inside", "names": ["Husk", "Rattle", "Chaff", "Cradle"], "with": ["sabre", "spear", "mace", "hatchet"],
		"text": "Feels little and hardly bleeds, but breaks easily. Ruin two limbs and they fall apart.",
		"pain": 0.45, "bleed": 0.3, "brittle": 1.5, "falls": 2, "body": {D.WEIGHT: -14}},
	"listener": {"title": "No Eyes", "names": ["Hush", "Whisper", "Tallow", "Moth"], "with": ["", "dagger", "sabre", "hatchet"],
		"text": "Hears you from any side, and ash does nothing. Their skin is thin and bleeds fast.",
		"eyeless": true, "bleed": 1.5, "body": {D.REFLEXES: 8}},
	"drowned": {"title": "Up From the Water", "names": ["Brine", "Sump", "Weir", "Silt"], "with": ["", "mace", "hatchet", "spear"],
		"text": "Cold and heavy. They never tire or run out of breath, but they are slow.",
		"tireless": true, "slow": 1.18, "body": {D.WEIGHT: 18, D.GRIP: 8}},
}
const ALL := "They feel no fear and will not yield."
const ODD := 12            ## Chance a parry loses against a blow from a wrong angle.
const DARK := 14           ## Control lost by anyone who needs to see.


static func of(a) -> Dictionary:
	if a == null or a.build == null:
		return Nobody
	return KINDS.get(a.build.get("who", {}).get("kind", ""), Nobody)


## Whether someone can fight without light.
static func hears(a) -> bool:
	return of(a).get("eyeless", false) or (a.build != null and a.build.get("mind", {}).get("open", 0) > 0)


static func known(kind: String) -> Array:
	return [KINDS[kind].text, ALL]
