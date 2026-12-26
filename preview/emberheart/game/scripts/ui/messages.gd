class_name Messages
extends CanvasLayer
## Everything the game says to the player, in four strengths:
## toast (a small reminder), banner (news, play goes on), boss_intro (stop and look),
## and the two endings, which take over the screen and wait for a button.

signal confirmed

const SMALL := preload("res://assets/fonts/pixel.fnt")
const BANNER := preload("res://assets/fonts/banner.fnt")
const RED := preload("res://assets/fonts/title_red.fnt")
const GOLD := preload("res://assets/fonts/title_gold.fnt")
const SCREEN := Vector2(320, 180)
const DARK_RED := Color(0.13, 0.0, 0.04, 0.82)
const NIGHT := Color(0.06, 0.05, 0.16, 0.72)
## An ending ignores buttons this long, because the player is still mashing attack.
const DEAF_TIME := 0.9

var _shake := 0.0
var _waiting := false
var _waited := 0.0
var _letters: Array[Label] = []
var _wave_letters := false
var _banner_tween: Tween
var _toast_tween: Tween
var _ending_tween: Tween

@onready var shade: ColorRect = $Shade
@onready var stripe: ColorRect = $Stripe
@onready var headline: Label = $Stripe/Headline
@onready var detail: Label = $Stripe/Detail
@onready var toast_label: Label = $Toast
@onready var top_bar: ColorRect = $TopBar
@onready var bottom_bar: ColorRect = $BottomBar
@onready var ending: Control = $Ending
@onready var summary: Label = $Ending/Summary
@onready var prompt: Label = $Ending/Prompt
@onready var embers: CPUParticles2D = $Ending/Embers
@onready var confetti: CPUParticles2D = $Ending/Confetti


func _ready() -> void:
	stripe.hide()
	toast_label.hide()
	clear()


func _process(delta: float) -> void:
	_shake = maxf(_shake - 5.0 * delta, 0.0)
	var reach := _shake * _shake * 5.0 * Fx.shake_strength
	offset = Vector2(randf_range(-reach, reach), randf_range(-reach, reach)).round()
	if not _waiting:
		return
	_waited += delta
	prompt.visible = prompt.text != "" and _waited > 1.6 and fmod(_waited, 1.0) < 0.7
	if _wave_letters and _waited > 1.4:
		for i in _letters.size():
			_letters[i].position.y = _letters[i].get_meta("home") + roundf(sin(_waited * 4.0 - i * 0.55) * 2.0)
	if _waited > DEAF_TIME and Input.is_action_just_pressed("attack"):
		_waiting = false
		confirmed.emit()


## A small reminder near the bottom. Repeats replace each other instead of piling up.
func toast(text: String, seconds := 1.1) -> void:
	toast_label.text = text
	toast_label.show()
	toast_label.modulate.a = 1.0
	if _toast_tween:
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.tween_interval(seconds)
	_toast_tween.tween_property(toast_label, "modulate:a", 0.0, 0.2)


## News that must not stop play: sweeps in, holds long enough to read, sweeps out.
func banner(text: String, more := "", seconds := 1.2) -> void:
	headline.text = text
	detail.text = more
	stripe.show()
	stripe.color.a = 0.0
	headline.position.x = -SCREEN.x
	detail.position.x = SCREEN.x
	if _banner_tween:
		_banner_tween.kill()
	_banner_tween = create_tween()
	_banner_tween.tween_property(stripe, "color:a", 0.55, 0.12)
	_banner_tween.parallel().tween_property(headline, "position:x", 0.0, 0.2).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_banner_tween.parallel().tween_property(detail, "position:x", 0.0, 0.25).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_banner_tween.tween_interval(seconds)
	_banner_tween.tween_property(headline, "position:x", SCREEN.x, 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_banner_tween.parallel().tween_property(detail, "position:x", -SCREEN.x, 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_banner_tween.parallel().tween_property(stripe, "color:a", 0.0, 0.18)
	_banner_tween.tween_callback(stripe.hide)


## Dark bars close in while the name is shown. Await it, then let the boss move.
func boss_intro(boss_name: String, more: String) -> void:
	var tween := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(top_bar, "position:y", 0.0, 0.3)
	tween.tween_property(bottom_bar, "position:y", SCREEN.y - bottom_bar.size.y, 0.3)
	_shake = 0.9
	banner(boss_name, more, 1.4)
	await get_tree().create_timer(1.9).timeout
	tween = create_tween().set_parallel()
	tween.tween_property(top_bar, "position:y", -top_bar.size.y, 0.2)
	tween.tween_property(bottom_bar, "position:y", SCREEN.y, 0.2)


## Red letters slam down one at a time over a darkened world.
func game_over(lines: String, ask: String) -> void:
	_begin_ending(lines, ask, DARK_RED, 0.35)
	_wave_letters = false
	_spell("GAME OVER", RED, 44.0)
	embers.emitting = true
	for i in _letters.size():
		var letter := _letters[i]
		var home: float = letter.get_meta("home")
		letter.position.y = -50.0
		var tween := letter.create_tween()
		tween.tween_interval(0.2 + i * 0.07)
		tween.tween_property(letter, "position:y", home, 0.13).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tween.tween_callback(func() -> void: _shake = maxf(_shake, 0.65))
		tween.tween_property(letter, "position:y", home - 4.0, 0.05)
		tween.tween_property(letter, "position:y", home, 0.05)
	# One heavy beat once the last letter has landed, then stillness.
	_ending_tween = create_tween()
	_ending_tween.tween_interval(0.2 + _letters.size() * 0.07 + 0.3)
	_ending_tween.tween_callback(func() -> void:
		_shake = 1.0
		for letter in _letters:
			Fx.flash(letter, 0.08))
	_ending_tween.tween_property(summary, "modulate:a", 1.0, 0.25)


## Gold letters spring up and keep dancing among confetti.
func game_cleared(lines: String, ask: String) -> void:
	_begin_ending(lines, ask, NIGHT, 0.6)
	_wave_letters = true
	_spell("GAME CLEARED!", GOLD, 46.0)
	confetti.emitting = true
	for i in _letters.size():
		var letter := _letters[i]
		var home: float = letter.get_meta("home")
		letter.position.y = SCREEN.y + 10.0
		var tween := letter.create_tween()
		tween.tween_interval(0.2 + i * 0.06)
		tween.tween_property(letter, "position:y", home, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_ending_tween = create_tween()
	_ending_tween.tween_interval(1.2)
	_ending_tween.tween_property(summary, "modulate:a", 1.0, 0.3)


func clear() -> void:
	if _ending_tween:
		_ending_tween.kill()
	for letter in _letters:
		letter.queue_free()
	_letters.clear()
	_waiting = false
	embers.emitting = false
	confetti.emitting = false
	ending.hide()
	shade.hide()


func _begin_ending(lines: String, ask: String, color: Color, fade: float) -> void:
	clear()
	if _banner_tween:
		_banner_tween.kill()
	stripe.hide()
	toast_label.hide()
	shade.color = Color(color, 0.0)
	shade.show()
	create_tween().tween_property(shade, "color:a", color.a, fade)
	summary.text = lines
	summary.modulate.a = 0.0
	prompt.text = ask
	prompt.hide()
	ending.show()
	_waiting = true
	_waited = 0.0


## One label for each letter, so that each can move by itself.
func _spell(text: String, font: FontFile, y: float) -> void:
	var size := font.fixed_size
	var widths: Array[float] = []
	for letter in text:
		widths.append(font.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x)
	var x := roundf((SCREEN.x - widths.reduce(func(a: float, b: float) -> float: return a + b, 0.0)) / 2.0)
	for i in text.length():
		if text[i] != " ":
			var label := Label.new()
			label.text = text[i]
			label.add_theme_font_override("font", font)
			label.add_theme_font_size_override("font_size", size)
			label.position = Vector2(x, y)
			label.set_meta("home", y)
			ending.add_child(label)
			_letters.append(label)
		x += widths[i]
