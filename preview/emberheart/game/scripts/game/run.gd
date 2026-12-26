extends Node
## Autoload "Run": everything the player has gained, in one place, with one reset and one save file.

signal changed

const SAVE := "user://emberheart.json"
const KEPT := ["place", "spells", "slots", "slot_count", "boons", "charms", "worn", "supplies", "ready_supply", "gifts", "defeats", "seconds"]

var place := 0
var spells: Array = []
var slots: Array = []  ## Spell ids, "" when empty.
var slot_count := 2
var boons := {}  ## Id to number taken.
var charms: Array = []
var worn: Array = []  ## Charm ids, "" when empty.
var supplies := {}
var ready_supply := "honey"
var gifts: Array = []  ## Chests opened and gifts taken, so they happen once.
var defeats := 0
var seconds := 0.0
## Comfort settings outlive a run.
var shake_on := true
var sound_on := true


func _ready() -> void:
	reset()


func reset() -> void:
	place = 0
	spells = ["fire"]
	slots = ["fire", "", ""]
	slot_count = 2
	boons = {}
	charms = []
	worn = ["", ""]
	supplies = {"honey": 1, "dew": 0, "flask": 0}
	ready_supply = "honey"
	gifts = []
	defeats = 0
	seconds = 0.0
	changed.emit()


## The sum of one stat over all boons taken and charms worn.
func stat(key: String) -> float:
	var total := 0.0
	for id: String in boons:
		total += Library.BOONS[id].stats.get(key, 0) * boons[id]
	for id: String in worn:
		if id:
			total += Library.CHARMS[id].stats.get(key, 0)
	return total


func gain(kind: String, id: String) -> void:
	match kind:
		"boon":
			boons[id] = int(boons.get(id, 0)) + 1
		"spell":
			if id not in spells:
				spells.append(id)
				_fill_first_empty(slots, slot_count, id)
		"charm":
			if id not in charms:
				charms.append(id)
				_fill_first_empty(worn, worn.size(), id)
		"supply":
			supplies[id] = mini(int(supplies[id]) + 1, Library.MOST_SUPPLIES)
			if not supplies[ready_supply]:
				ready_supply = id
	changed.emit()


## New things work at once; the satchel is for changing your mind.
func _fill_first_empty(list: Array, count: int, id: String) -> void:
	for i in count:
		if not list[i]:
			list[i] = id
			return


func open_third_slot() -> void:
	slot_count = 3
	for id: String in spells:
		if id not in slots:
			_fill_first_empty(slots, slot_count, id)
	changed.emit()


## Puts a spell or charm in a slot. If it sits in another slot, the two swap.
func equip(list: Array, slot: int, id: String) -> void:
	var elsewhere := list.find(id) if id else -1
	if elsewhere >= 0:
		list[elsewhere] = list[slot]
	list[slot] = id
	changed.emit()


## Uses up one of the ready supply and returns its id, or "" when there is none.
func take_supply() -> String:
	var id := ready_supply
	if not supplies[id]:
		return ""
	supplies[id] -= 1
	if not supplies[id]:
		for other: String in supplies:
			if supplies[other]:
				ready_supply = other
	changed.emit()
	return id


## Up to `count` different things that can still be gained.
func offer(kind: String, count := 3) -> Array:
	var pool: Array = Library.table(kind).keys().filter(func(id: String) -> bool: return can_gain(kind, id))
	pool.shuffle()
	return pool.slice(0, count)


func can_gain(kind: String, id: String) -> bool:
	match kind:
		"boon":
			var boon: Dictionary = Library.BOONS[id]
			return boons.get(id, 0) < boon.max and boon.get("needs", "fire") in spells
		"spell":
			return id not in spells
		"charm":
			return id not in charms
	return supplies[id] < Library.MOST_SUPPLIES


func has_save() -> bool:
	return FileAccess.file_exists(SAVE)


func save() -> void:
	var data := {}
	for key: String in KEPT:
		data[key] = get(key)
	var file := FileAccess.open(SAVE, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(data))


func load_save() -> bool:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(SAVE)) if has_save() else null
	if not data is Dictionary or not data.has_all(KEPT):
		return false
	reset()
	for key: String in KEPT:
		set(key, data[key])
	# JSON turns whole numbers into fractions.
	for counts: Dictionary in [boons, supplies]:
		for id: String in counts:
			counts[id] = int(counts[id])
	place = clampi(place, 0, Library.last_place())
	changed.emit()
	return true


func erase_save() -> void:
	if has_save():
		DirAccess.remove_absolute(SAVE)
