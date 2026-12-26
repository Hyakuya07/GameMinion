class_name Library
extends RefCounted
## All content: spells, boons, charms, supplies, places and dialogue. Balancing is editing these tables.

static var _pictures := {}

## Costs are multiples of 25, because the mana bar has one segment for each 25.
const SPELLS := {
	"fire": {"name": "FIRE BOLT", "text": "BURNS THE GROUND\nWHERE IT LANDS", "cost": 25, "wait": 0.6, "gather": "fire_gather", "scene": "res://scenes/combat/fire_bolt.tscn"},
	"spark": {"name": "SPARK", "text": "NEVER MISSES.\nJUMPS TO 3 FOES", "cost": 25, "wait": 0.5, "gather": "spark_gather", "scene": "res://scenes/combat/spark.tscn"},
	"gale": {"name": "GALE", "text": "THROWS FOES BACK\nAND SWEEPS SHOTS", "cost": 25, "wait": 0.6, "gather": "gale_gather", "scene": "res://scenes/combat/gale.tscn"},
	"frost": {"name": "FROST RING", "text": "HITS ALL AROUND\nAND SLOWS THEM", "cost": 50, "wait": 0.8, "gather": "frost_gather", "scene": "res://scenes/combat/frost.tscn"},
	"ward": {"name": "WARD", "text": "STOPS THE NEXT\nBLOW FOR YOU", "cost": 75, "wait": 0.8, "gather": "ward_gather", "scene": "res://scenes/combat/ward.tscn"},
}

## "stats" are added together by Run.stat. "needs" is a spell that must be known first.
const BOONS := {
	"crescent": {"name": "CRESCENT", "text": "THE THIRD STRIKE\nTHROWS A WAVE", "max": 1, "stats": {"crescent": 1}},
	"weight": {"name": "HEAVY HAND", "text": "THIRD STRIKE\nHURTS 1 MORE", "max": 2, "stats": {"finisher": 1}},
	"siphon": {"name": "SIPHON", "text": "SWORD HITS GIVE\nBACK MANA", "max": 2, "stats": {"siphon": 5}},
	"reach": {"name": "LONG REACH", "text": "THE SWORD HITS\nA WIDER AREA", "max": 1, "stats": {"reach": 0.4}},
	"quick": {"name": "QUICK WRIST", "text": "STRIKE A QUARTER\nFASTER", "max": 1, "stats": {"quick": 0.25}},
	"heart": {"name": "STOUT HEART", "text": "ONE MORE HEART", "max": 3, "stats": {"hearts": 1}},
	"well": {"name": "DEEP WELL", "text": "ROOM FOR ONE\nMORE MANA PART", "max": 2, "stats": {"mana": 25}},
	"flow": {"name": "FLOW", "text": "MANA RETURNS\nMUCH FASTER", "max": 2, "stats": {"flow": 0.5}},
	"breath": {"name": "SECOND BREATH", "text": "HEAL 2 MORE\nBETWEEN FIGHTS", "max": 1, "stats": {"breath": 2}},
	"cinder": {"name": "CINDER STEP", "text": "ROLLING LEAVES\nFIRE BEHIND", "max": 1, "stats": {"cinder": 1}},
	"split": {"name": "SPLIT FLAME", "text": "FIRE BOLT FLIES\nIN THREE PARTS", "max": 1, "needs": "fire", "stats": {"split": 1}},
	"storm": {"name": "STORM", "text": "SPARK JUMPS TO\n2 MORE FOES", "max": 1, "needs": "spark", "stats": {"storm": 2}},
	"cutting": {"name": "CUTTING WIND", "text": "GALE HURTS\n2 MORE", "max": 1, "needs": "gale", "stats": {"cutting": 2}},
	"shatter": {"name": "SHATTER", "text": "SWORD HURTS COLD\nFOES 1 MORE", "max": 1, "needs": "frost", "stats": {"shatter": 1}},
	"bulwark": {"name": "BULWARK", "text": "A BROKEN WARD\nBURSTS OUTWARD", "max": 1, "needs": "ward", "stats": {"bulwark": 1}},
}

const CHARMS := {
	"thorn": {"name": "THORN BAND", "text": "FOES THAT TOUCH YOU ARE HURT FOR 2", "stats": {"thorns": 2}},
	"heartwood": {"name": "HEARTWOOD", "text": "2 MORE HEARTS, BUT YOU WALK SLOWER", "stats": {"hearts": 2, "speed": -0.12}},
	"feather": {"name": "SWIFT FEATHER", "text": "WALK FASTER AND ROLL FURTHER", "stats": {"speed": 0.15, "roll": 0.25}},
	"moon": {"name": "MOONSTONE", "text": "MANA RETURNS MUCH FASTER", "stats": {"flow": 0.5}},
	"fang": {"name": "GLASS FANG", "text": "EVERY STRIKE HURTS 1 MORE, BUT 2 FEWER HEARTS", "stats": {"sword": 1, "hearts": -2}},
	"acorn": {"name": "LUCKY ACORN", "text": "FALLEN FOES OFTEN LEAVE A HEART", "stats": {"luck": 0.25}},
	"ink": {"name": "BLOOD INK", "text": "OUT OF MANA? SPELLS COST A HEART INSTEAD", "stats": {"ink": 1}},
}

const SUPPLIES := {
	"honey": {"name": "HONEY", "text": "HEALS 3 HEARTS"},
	"dew": {"name": "STAR DEW", "text": "FILLS YOUR MANA"},
	"flask": {"name": "FIRE FLASK", "text": "BURSTS AROUND YOU, HURTS 3"},
}
const MOST_SUPPLIES := 3

const MOBS := {
	"s": "res://scenes/mobs/slime.tscn",
	"p": "res://scenes/mobs/spitter.tscn",
	"b": "res://scenes/mobs/bat.tscn",
	"c": "res://scenes/mobs/boar.tscn",
	"S": "res://scenes/mobs/slime_gold.tscn",
	"P": "res://scenes/mobs/spitter_frost.tscn",
	"K": "res://scenes/mobs/slime_king.tscn",
	"G": "res://scenes/mobs/golem.tscn",
}

## The journey, in order. "fights" has one text for each fight and one letter for each mob.
## "prize": what the ember becomes. "chest": where one stands and what is inside.
const PLACES := [
	{"id": "home", "name": "OAKHOLLOW", "map": "oakhollow"},
	{"name": "MEADOW ROAD", "part": "1/4", "map": "arena", "fights": ["ss", "sss"], "prize": "boon"},
	{"name": "MEADOW ROAD", "part": "2/4", "map": "ponds", "fights": ["ps", "bbb", "pssb"], "prize": "spell", "chest": {"at": [372, 232], "supply": "honey"}},
	{"name": "MEADOW ROAD", "part": "3/4", "map": "orchard", "fights": ["c", "sspb", "csbb"], "prize": "boon", "chest": {"at": [90, 72], "charm": true}},
	{"id": "king", "name": "MEADOW ROAD", "part": "4/4", "map": "arena", "fights": ["K"], "prize": "boon"},
	{"id": "halfway", "name": "OAKHOLLOW", "map": "oakhollow"},
	{"id": "hollow", "name": "COLD HOLLOW", "part": "1/3", "map": "hollow_edge", "fights": ["SS", "Pss", "SSbb"], "prize": "boon", "chest": {"at": [360, 72], "supply": "flask"}},
	{"name": "COLD HOLLOW", "part": "2/3", "map": "hollow_lake", "fights": ["Ssbb", "PPb", "SPcb"], "prize": "spell", "chest": {"at": [84, 236], "charm": true}},
	{"name": "COLD HOLLOW", "part": "3/3", "map": "hollow_deep", "fights": ["ccb", "SSp", "cPS"], "prize": "boon", "chest": {"at": [366, 238], "supply": "dew"}},
	{"id": "ruins", "name": "OLD RUINS", "part": "1/3", "map": "ruins_gate", "fights": ["sssss", "PPbb", "ccSS"], "prize": "spell", "chest": {"at": [96, 72], "supply": "honey"}},
	{"name": "OLD RUINS", "part": "2/3", "map": "ruins_hall", "fights": ["SSPb", "ccPP", "SSccbb"], "prize": "boon", "chest": {"at": [356, 72], "charm": true}},
	{"id": "bram", "name": "OLD RUINS", "part": "3/3", "map": "ruins_heart", "fights": ["G"], "prize": "end"},
	{"id": "ending", "name": "OAKHOLLOW", "map": "oakhollow"},
]

## Dialogue: [who, line]. Lines wrap by themselves and stay until a button is pressed.
const TALK := {
	"opening": [
		["MAREN", "WREN! YOU SAW IT TOO. THE EMBERHEART HAS BROKEN, AND THE LANTERN IS DARK."],
		["MAREN", "WITHOUT ITS FLAME THE WILD HAS TURNED ON US. BRAM WENT OUT TO GUARD THE ROAD. HE HAS NOT COME BACK."],
		["WREN", "THEN I WILL GO. WHERE IS THE FLAME NOW?"],
		["MAREN", "THE SLIME KING SWALLOWED HALF OF IT, EAST ON THE MEADOW ROAD. TAKE THIS SPARK OF FIRE."],
		["MAREN", "EMBERS WILL COME TO YOU AS YOU WIN. YOU CHOOSE WHAT THEY BECOME."],
	],
	"maren_home": [["MAREN", "FOLLOW THE ROAD EAST, WREN. WATCH FOR THE MOMENT A FOE REARS UP, THEN ROLL."]],
	"pip_home": [
		["PIP", "YOU'RE GOING OUT THERE? THEN TAKE ONE OF MY CHARMS! JUST ONE. I COUNTED THEM."],
	],
	"pip_done": [["PIP", "CHARMS WORK WHEN YOU WEAR THEM. LOOK IN YOUR SATCHEL. AND BRING BRAM HOME, OK?"]],
	"king_won": [
		["WREN", "HALF THE HEART. IT IS WARM. BUT... IT SOUNDS LIKE SOMEONE CRYING."],
		["WREN", "MAREN SHOULD HEAR THIS."],
	],
	"halfway": [
		["MAREN", "HALF THE FLAME! AND YOUR HANDS AREN'T BURNED?"],
		["WREN", "IT CRIES, MAREN. IT CRIES IN BRAM'S VOICE."],
		["MAREN", "...THEN I MUST TELL YOU. THE HEART WAS CRACKING FOR YEARS. I ASKED BRAM TO HOLD IT TOGETHER, INSIDE HIS OWN CHEST."],
		["MAREN", "ALONE. HE NEVER COMPLAINED, SO I NEVER ASKED AGAIN. IT BROKE HIM."],
		["WREN", "THEN HE ISN'T OUR ENEMY. HE IS HURT."],
		["MAREN", "HE IS IN THE OLD RUINS, PAST THE COLD HOLLOW. THE FLAME IS STRONGER NOW: YOU CAN HOLD A THIRD SPELL."],
	],
	"maren_halfway": [["MAREN", "PLEASE BRING HIM HOME. I OWE HIM MORE THAN AN APOLOGY."]],
	"pip_halfway": [["PIP", "BRAM USED TO CARRY ME ON HIS SHOULDER. HE'S NOT BAD. HE'S JUST TOO HOT! HERE, TAKE SOMETHING."]],
	"hollow": [["WREN", "SO COLD. WITH NO FLAME, THE FROST CAME DOWN FROM THE HILLS."]],
	"ruins": [["WREN", "THESE BURNS ON THE STONE... BRAM CAME THIS WAY."]],
	"bram": [
		["BRAM", "STAY... BACK... LITTLE ONE. IT BURNS. I MUST... HOLD IT..."],
		["WREN", "YOU HELD IT LONG ENOUGH, BRAM. LET GO!"],
	],
	"bram_won": [
		["BRAM", "...QUIET. IT IS QUIET NOW."],
		["WREN", "COME HOME. WE WILL CARRY IT TOGETHER."],
	],
	"ending": [
		["MAREN", "BRAM... I AM SORRY. I ASKED YOU TO CARRY WHAT BELONGED TO ALL OF US."],
		["BRAM", "HEAVY THINGS... ARE LIGHTER... WITH MORE HANDS."],
		["PIP", "SO LET'S SHARE IT! ONE LITTLE LANTERN FOR EVERY DOOR!"],
		["WREN", "THEN IT CAN NEVER GO OUT ALL AT ONCE."],
	],
}


static func last_place() -> int:
	return PLACES.size() - 1


static func place_index(id: String) -> int:
	for i in PLACES.size():
		if PLACES[i].get("id", "") == id:
			return i
	return -1


## The table an entry of this kind ("spell", "boon", "charm" or "supply") comes from.
static func table(kind: String) -> Dictionary:
	return {"spell": SPELLS, "boon": BOONS, "charm": CHARMS, "supply": SUPPLIES}[kind]


static func icon(kind: String, id: String) -> Texture2D:
	return picture("res://assets/sprites/icon_%s_%s.png" % [kind, id])


## Keeps what it loads: a texture drawn in _draw() turns white if nothing else holds on to it.
static func picture(path: String) -> Texture2D:
	if path not in _pictures:
		_pictures[path] = load(path)
	return _pictures[path]
