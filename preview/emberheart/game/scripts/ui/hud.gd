class_name Hud
extends CanvasLayer
## Hearts, mana, spells, the name of the place and the boss's health.

const FULL := preload("res://assets/sprites/heart.png")
const EMPTY := preload("res://assets/sprites/heart_empty.png")

var _lag: Tween

@onready var hearts: HBoxContainer = $Hearts
@onready var mana: ManaBar = $Mana
@onready var place: Label = $Place
@onready var spells: SpellBar = $Spells
@onready var keys: Label = $Keys
@onready var boss: Control = $Boss
@onready var boss_name: Label = $Boss/Name
@onready var boss_bar: TextureProgressBar = $Boss/Bar
@onready var boss_lag: TextureProgressBar = $Boss/Lag


func _ready() -> void:
	boss.hide()
	Keys.changed.connect(_name_keys)
	_name_keys()


## The hints always name the controls in use.
func _name_keys() -> void:
	keys.text = "%s WALK  %s SWORD  %s FIRE  %s ROLL" % [Keys.label("move"), Keys.label("attack"), Keys.label("spell"), Keys.label("roll")]


func watch(player: Player) -> void:
	spells.player = player
	player.health_changed.connect(show_health)
	player.mana_changed.connect(show_mana)
	player.mana_short.connect(refuse_spell)
	show_health(player.health, player.max_health)
	show_mana(player.mana, player.max_mana)


func show_health(health: int, max_health: int) -> void:
	while hearts.get_child_count() < max_health:
		hearts.add_child(TextureRect.new())
	for i in hearts.get_child_count():
		(hearts.get_child(i) as TextureRect).texture = FULL if i < health else EMPTY
		hearts.get_child(i).visible = i < max_health


func show_mana(amount: float, max_amount: float) -> void:
	mana.show_mana(amount, max_amount)


## Shakes the bar, so the eye goes to the reason.
func refuse_spell() -> void:
	Fx.flash(mana, 0.08)
	var home := 5.0
	var tween := create_tween()
	for shift: float in [-2.0, 2.0, -1.0, 1.0, 0.0]:
		tween.tween_property(mana, "position:x", home + shift, 0.04)


func show_boss(fighter: Boss) -> void:
	boss_name.text = fighter.title
	boss_bar.max_value = fighter.max_health
	boss_lag.max_value = fighter.max_health
	boss_lag.value = 0
	boss_bar.value = 0
	boss.show()
	keys.hide()  # Both live at the bottom.
	# Filling up is part of the entrance.
	var tween := create_tween().set_parallel()
	tween.tween_property(boss_bar, "value", float(fighter.health), 0.9)
	tween.tween_property(boss_lag, "value", float(fighter.health), 0.9)
	fighter.health_changed.connect(_show_boss_health)


func hide_boss() -> void:
	boss.hide()


func _show_boss_health(health: int, _max_health: int) -> void:
	boss_bar.value = health
	Fx.flash(boss_bar, 0.05)
	# The lost part lingers in yellow, so each hit's worth can be seen.
	if _lag:
		_lag.kill()
	_lag = create_tween()
	_lag.tween_interval(0.35)
	_lag.tween_property(boss_lag, "value", float(health), 0.3)
