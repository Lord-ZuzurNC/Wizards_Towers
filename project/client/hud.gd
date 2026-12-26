class_name Hud
extends CanvasLayer
## The player's numbers along the bottom of the screen, what the interact key would do, the
## spell bar along the top, the season in the top-right corner, the peace shield in the
## top-left one, the end of a run, the level-up card choice and the Grimoire editor.
##
## Every key is named as the player's keyboard prints it (see [KeyLabels]).
##
## A level-up never opens its choice by itself: the world does not pause, so a choice that
## covered the screen mid-fight would be a trap (CARDS.md, The level-up choice). A badge
## says a choice waits; [kbd]C[/kbd] opens it, a click takes a card, [kbd]C[/kbd] again
## closes it untouched. [kbd]G[/kbd] opens and closes the [GrimoireEditor] the same way; only
## one of the two panels is open at a time.
##
## Text uses the project theme's font, Pixel Operator, at the 16 pixels it is drawn for:
## any other size breaks its pixel grid.

## Every colour here is from BLK NX64 (ART_DIRECTION.md).
const TEXT_COLOR := Color("ffffff")
const BADGE_COLOR := Color("ffe091")
const PANEL_COLOR := Color("12173dee")
const BAND_COLOR := Color("12173d")
## How long the end of a run stays on screen.
const ENDING_SECONDS := 4.0
const CARD_COLOR := Color("293268")
const CARD_SIZE := Vector2(120, 160)

## The connection state; [code]main.gd[/code] writes to it. Shown until the session opens,
## and again if it ends.
var connection := Label.new()
## Where the player is: a room, or the biome underfoot on a world map. Shown in place of
## the connection state while the session is open.
var location := Label.new()
## Says how many card choices wait; hidden when none does.
var badge := Label.new()
## Says what the interact key would do here; empty when it would do nothing.
var prompt := Label.new()
## The season, and the time left in it.
var season := Label.new()
## Says how the last run ended, for a few seconds after it did; or how the player's own
## wizard died, until a new world begins.
var ending := Label.new()
## Shown while the player's peace shield is up (GLOSSARY.md, peace shield).
var peace_shield := Label.new()
## Opened and closed by the [code]open_grimoire[/code] action.
var grimoire_editor: GrimoireEditor

var _world: ClientWorld
var _numbers := Label.new()
var _panel := Control.new()
var _row := HBoxContainer.new()
var _spell_bar: SpellBar
## Counts what [member ending] has shown, so a run's timer never hides a later death.
var _endings_shown := 0
## The count of [member _endings_shown] when the last death showed.
var _death_shown := -1
## Whether the last state update had the player's wizard dead.
var _was_dead := false


func _init(world: ClientWorld) -> void:
	_world = world
	_world.status_changed.connect(_refresh_numbers)
	_world.card_choices_changed.connect(_refresh_choices)
	_world.run_ended.connect(_on_run_ended)
	_world.wizard_died.connect(_on_wizard_died)
	# An opaque band under the text: a world map scrolls on beneath it.
	var band := ColorRect.new()
	band.color = BAND_COLOR
	band.position = Vector2(0, 320)
	band.size = Vector2(640, 40)
	add_child(band)
	# Two lines below the room, which fills the top 320 of the 360 lines: on the left what
	# is, on the right what to do.
	_numbers.position = Vector2(8, 320)
	connection.position = Vector2(8, 339)
	location.position = Vector2(8, 339)
	location.hide()
	for label: Label in [badge, prompt]:
		label.size = Vector2(316, 18)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	badge.position = Vector2(316, 320)
	prompt.position = Vector2(316, 339)
	for label: Label in [connection, location, _numbers]:
		label.add_theme_color_override(&"font_color", TEXT_COLOR)
	for label: Label in [badge, prompt]:
		label.add_theme_color_override(&"font_color", BADGE_COLOR)
	for label: Label in [connection, location, _numbers, badge, prompt]:
		add_child(label)
	_spell_bar = SpellBar.new(_world)
	add_child(_spell_bar)
	var corner := ColorRect.new()
	corner.color = BAND_COLOR
	corner.position = Vector2(536, 0)
	corner.size = Vector2(104, 20)
	add_child(corner)
	season.position = Vector2(536, 1)
	season.size = Vector2(100, 18)
	season.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	season.add_theme_color_override(&"font_color", TEXT_COLOR)
	add_child(season)
	peace_shield.text = "Peace shield"
	peace_shield.position = Vector2(0, 0)
	peace_shield.size = Vector2(104, 20)
	peace_shield.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	peace_shield.add_theme_color_override(&"font_color", BADGE_COLOR)
	peace_shield.hide()
	add_child(peace_shield)
	ending.position = Vector2(0, 150)
	ending.size = Vector2(640, 40)
	ending.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ending.add_theme_color_override(&"font_color", BADGE_COLOR)
	var ending_back := StyleBoxFlat.new()
	ending_back.bg_color = BAND_COLOR
	ending_back.anti_aliasing = false
	ending.add_theme_stylebox_override(&"normal", ending_back)
	# The same band behind the peace shield as behind the season, opposite it.
	peace_shield.add_theme_stylebox_override(&"normal", ending_back)
	ending.hide()
	add_child(ending)
	_build_panel()
	grimoire_editor = GrimoireEditor.new(_world)
	add_child(grimoire_editor)
	_refresh_choices()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"open_card_choice"):
		toggle_choice()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"open_grimoire"):
		toggle_grimoire()
		get_viewport().set_input_as_handled()


## Shows where the player is in place of the connection state, or the other way round.
func show_location(shown: bool) -> void:
	location.visible = shown
	connection.visible = not shown


## Opens the oldest waiting choice, or closes the open one without taking anything.
func toggle_choice() -> void:
	if _panel.visible:
		_panel.hide()
	elif _world.pending_choices > 0:
		grimoire_editor.hide()
		_panel.show()
	_refresh_mouse()


func is_choice_open() -> bool:
	return _panel.visible


## Opens the Grimoire editor, closing the card choice if it is open, or closes the editor.
func toggle_grimoire() -> void:
	if grimoire_editor.visible:
		grimoire_editor.hide()
	else:
		_panel.hide()
		grimoire_editor.show()
	_refresh_mouse()


func is_grimoire_open() -> bool:
	return grimoire_editor.visible


func _build_panel() -> void:
	_panel.hide()
	_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = PANEL_COLOR
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_panel.add_child(shade)
	var title := Label.new()
	title.text = "Level up: take one card"
	title.add_theme_color_override(&"font_color", TEXT_COLOR)
	title.position = Vector2(0, 40)
	title.size = Vector2(640, 20)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_panel.add_child(title)
	_row.position = Vector2(110, 90)
	_row.add_theme_constant_override(&"separation", 20)
	_panel.add_child(_row)
	add_child(_panel)


func _refresh_numbers() -> void:
	var status := _world.status
	_numbers.text = (
		"Health %d/%d  Mana %d/%d  Level %d  XP %d/%d  Gold %d"
		% [
			status.health,
			status.max_health,
			status.mana,
			status.mana_pool,
			status.wizard_level,
			status.xp,
			status.xp_to_next,
			status.gold,
		]
	)
	prompt.text = _prompt_text()
	location.text = _world.location_name() + _effects_text()
	peace_shield.visible = status.peace_shield_active
	if _was_dead and not status.is_dead:
		# A fresh wizard: the death banner goes, unless a run's end has replaced it since.
		_hide_ending(_death_shown)
	_was_dead = status.is_dead
	var seconds := ceili(float(status.season_ticks_left) / Simulation.TICK_RATE)
	season.text = "%s %s" % [Season.label(status.season), _duration_text(seconds)]


## Minutes and seconds under an hour, hours and minutes from there.
func _duration_text(seconds: int) -> String:
	if seconds < 3600:
		return "%d:%02d" % [seconds / 60, seconds % 60]
	return "%dh%02d" % [seconds / 3600, seconds / 60 % 60]


func _effects_text() -> String:
	var effects := _world.status.effects
	var text := ""
	if effects & StateUpdate.BURNING:
		text += ", burning"
	if effects & StateUpdate.SLOWED:
		text += ", slowed"
	return text


func _on_run_ended(kind: int) -> void:
	ending.text = "%s\nA new world begins" % WorldEnding.label(kind)
	ending.show()
	_endings_shown += 1
	get_tree().create_timer(ENDING_SECONDS).timeout.connect(_hide_ending.bind(_endings_shown))


## Stays up until a new world begins, as a dead wizard has nothing else to do.
func _on_wizard_died(kind: int) -> void:
	ending.text = "%s\nA new world begins once no wizard is left alive" % WizardEnding.label(kind)
	ending.show()
	_endings_shown += 1
	_death_shown = _endings_shown


## Hides [member ending] unless something else has shown since [param shown].
func _hide_ending(shown: int) -> void:
	if shown == _endings_shown:
		ending.hide()


func _prompt_text() -> String:
	var index := _world.village_in_reach()
	if index < 0:
		return ""
	var title := _world.room.villages[index].title
	var status := _world.status
	match _world.village_verdict(index):
		VillagePurchase.Verdict.ALLOWED:
			return "%s: buy %s, %d gold" % [
				KeyLabels.for_action(&"interact"),
				title,
				status.village_price,
			]
		VillagePurchase.Verdict.OWNED:
			if _world.owns_village(index):
				return "%s is yours" % title
			return "%s is held by another wizard" % title
		VillagePurchase.Verdict.LEVEL_TOO_LOW:
			return "Level %d to hold a second village" % VillagePurchase.SECOND_VILLAGE_LEVEL
		VillagePurchase.Verdict.NOT_ENOUGH_GOLD:
			return "%s: %d gold, you have %d" % [title, status.village_price, status.gold]
	return ""


func _refresh_choices() -> void:
	var pending := _world.pending_choices
	badge.text = (
		"%d card choice%s: press %s"
		% [pending, "" if pending == 1 else "s", KeyLabels.for_action(&"open_card_choice")]
	)
	badge.visible = pending > 0
	for child in _row.get_children():
		child.queue_free()
	for i in _world.offered_cards.size():
		_row.add_child(_card_button(_world.offered_cards[i], i))
	if pending == 0:
		_panel.hide()
		_refresh_mouse()


func _card_button(card: Card, index: int) -> Button:
	var button := Button.new()
	button.custom_minimum_size = CARD_SIZE
	button.text = "%s\n\n%s" % [card.title, Rarity.label(card.rarity)]
	button.autowrap_mode = TextServer.AUTOWRAP_WORD
	var grade := Rarity.color(card.rarity)
	button.add_theme_color_override(&"font_color", grade)
	button.add_theme_color_override(&"font_hover_color", TEXT_COLOR)
	for state: StringName in [&"normal", &"hover", &"pressed", &"focus"]:
		var box := StyleBoxFlat.new()
		box.bg_color = CARD_COLOR if state != &"hover" else CARD_COLOR.lightened(0.15)
		box.border_color = grade
		box.set_border_width_all(3 if card.rarity == Rarity.COMMON else 5)
		box.set_corner_radius_all(4)
		# Rounded corners stay on the pixel grid: no half-transparent pixels at the curve.
		box.anti_aliasing = false
		button.add_theme_stylebox_override(state, box)
	button.pressed.connect(_on_card_pressed.bind(index))
	return button


## Choices open one at a time: taking a card closes this one, even when another waits.
func _on_card_pressed(index: int) -> void:
	_world.take_card(index)
	_panel.hide()
	_refresh_mouse()


## A click on an open panel casts nothing.
func _refresh_mouse() -> void:
	_world.ui_has_mouse = _panel.visible or grimoire_editor.visible


## The ten Grimoire positions along the top of the screen, in two rows as the keys sit:
## the plain keys, then the same keys with Shift. Each cell names its key and wears its
## spell's colour, dimmed while it cools down, with the time left shrinking underneath.
class SpellBar:
	extends Control

	const CELL := Vector2(56, 19)
	const GAP := 4.0
	const ORIGIN := Vector2(184, 2)
	const LOCKED_COLOR := Color("1d1a59")
	const COOLING_COLOR := Color("293268")
	const COOLING_TEXT_COLOR := Color("909edd")
	const KEY_COLOR := Color("12173d")

	var _world: ClientWorld
	var _labels: Array[Label] = []


	func _init(world: ClientWorld) -> void:
		_world = world
		_world.status_changed.connect(queue_redraw)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var shift := Label.new()
		shift.text = "Shift"
		shift.position = ORIGIN + Vector2(-44, CELL.y + GAP)
		shift.add_theme_color_override(&"font_color", TEXT_COLOR)
		add_child(shift)
		for i in Grimoire.MAX_POSITIONS:
			var label := Label.new()
			label.position = _cell(i).position
			label.size = CELL
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			label.add_theme_color_override(&"font_color", KEY_COLOR)
			label.text = KeyLabels.for_action(ClientWorld.cast_action(i + 1)).trim_prefix("Shift+")
			add_child(label)
			_labels.append(label)


	func _draw() -> void:
		var status := _world.status
		var spells: Array[PlaceholderSpell] = []
		if _world.values != null:
			spells = _world.values.spells
		for i in Grimoire.MAX_POSITIONS:
			var cell := _cell(i)
			var open := i < status.grimoire_positions and i < spells.size()
			if not open:
				draw_rect(cell, LOCKED_COLOR)
				_labels[i].add_theme_color_override(&"font_color", COOLING_TEXT_COLOR)
				continue
			# The placeholder spell gives only the colour; the cooldown is the real spell's.
			var color := spells[i].color
			var share := cooldown_share(_world, i)
			# Cooling: the palette's dark blue, the spell's colour only in the shrinking bar,
			# so no shade outside BLK NX64 is ever made up.
			draw_rect(cell, COOLING_COLOR if share > 0.0 else color)
			var text_color := COOLING_TEXT_COLOR if share > 0.0 else KEY_COLOR
			_labels[i].add_theme_color_override(&"font_color", text_color)
			if share > 0.0:
				var bar := Rect2(cell.position.x, cell.end.y - 4, roundf(cell.size.x * share), 4)
				draw_rect(bar, color)


	## The share of Grimoire position [param index] + 1's cooldown still to run, 0.0 to 1.0:
	## the ticks the server says are left, over the full cooldown of the real [Spell] in
	## that position of [member ClientWorld.grimoire].
	static func cooldown_share(world: ClientWorld, index: int) -> float:
		var cooldowns := world.status.cooldowns
		var left := cooldowns[index] if index < cooldowns.size() else 0
		if left <= 0:
			return 0.0
		var full := roundi(world.grimoire[index].cooldown() * Simulation.TICK_RATE)
		return clampf(float(left) / maxi(1, full), 0.0, 1.0)


	## The cell of Grimoire position [param index] + 1.
	func _cell(index: int) -> Rect2:
		var column := index % 5
		var row := floori(index / 5.0)
		return Rect2(ORIGIN + Vector2(column * (CELL.x + GAP), row * (CELL.y + GAP)), CELL)
