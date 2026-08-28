extends Node2D
## Orchestrates the whole match: input, the combo buffer, stamina, the enemy
## attack/block exchange, currency, and the HUD. Builds its own UI in code
## (rather than a hand-authored .tscn) so it's reliable to read and to tweak
## without a visual editing pass.

const GAME_W := 340.0
const GAME_H := 480.0
const PLAYER_POS := Vector2(96, 330)
const ENEMY_BASE_X := 236.0
const ENEMY_BASE_Y := 300.0

const SAVE_PATH := "user://combo_alley_save.json"

# --- world nodes ---
var world_root: Node2D
var background: ArenaBackground
var player: Fighter
var enemy: Enemy
var vfx: VFXLayer

# --- UI nodes ---
var kos_label: Label
var coins_label: Label
var player_hp_bar: ProgressBar
var enemy_hp_bar: ProgressBar
var enemy_name_label: Label
var weak_chip: Label
var elem_chip: Label
var stamina_pips: Array = []
var combo_track: HBoxContainer
var center_banner: Label
var tip_label: Label
var incoming_panel: Control
var incoming_fill: ColorRect
var btn_punch: Button
var btn_kick: Button
var btn_block: Button

# --- match state ---
var ko_count := 0
var enemy_index := 0
var coins := 0
var player_hp := 100.0
var player_max_hp := 100.0
var shake := 0.0
var cam_punch := 0.0
var hit_stop_t := 0.0

var stamina := float(Constants.STAMINA_MAX)
var buffer: Array = []
var last_input_time := -999.0

var banner_timer := 0.0
var tip_shown := false
var tip_timer := 5.0

var enemy_attack: Dictionary = {}   # {type, t}
var player_hit_flash_t := 0.0
var knocked_down_t := 0.0
var block_cooldown_t := 0.0

var elapsed := 0.0

func _ready() -> void:
	randomize()
	_load_coins()
	_build_world()
	_build_ui()
	_spawn_enemy()
	_update_player_bar()
	_update_stamina_ui()
	_update_coins_ui()
	get_viewport().size_changed.connect(_on_viewport_resized)

# ---------------------------------------------------------------- SAVE DATA

func _load_coins() -> void:
	if FileAccess.file_exists(SAVE_PATH):
		var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
		var data = JSON.parse_string(f.get_as_text())
		if typeof(data) == TYPE_DICTIONARY and data.has("coins"):
			coins = int(data.coins)

func _save_coins() -> void:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify({ "coins": coins }))

# ---------------------------------------------------------------- BUILD WORLD

func _build_world() -> void:
	world_root = Node2D.new()
	add_child(world_root)

	background = ArenaBackground.new()
	world_root.add_child(background)

	player = Fighter.new()
	player.facing = 1
	player.color = Color("#5c96ff")
	player.dim = Color("#1c3f7a")
	player.base_position = PLAYER_POS
	world_root.add_child(player)

	enemy = Enemy.new()
	enemy.facing = -1
	world_root.add_child(enemy)
	enemy.defeated_changed.connect(_on_enemy_defeated_changed)
	enemy.bounced.connect(_on_enemy_bounced)

	vfx = VFXLayer.new()
	world_root.add_child(vfx)

var _arena_base_pos := Vector2.ZERO
var _arena_base_scale := Vector2.ONE
var _arena_center_screen := Vector2.ZERO

func _layout_world() -> void:
	var vp: Vector2 = get_viewport_rect().size
	var margin_x := 20.0
	var top_reserved := 96.0
	var bottom_reserved := 300.0
	var avail_w: float = vp.x - margin_x * 2.0
	var avail_h: float = vp.y - top_reserved - bottom_reserved
	var fit_scale: float = min(avail_w / GAME_W, avail_h / GAME_H)
	var box_w := GAME_W * fit_scale
	var box_h := GAME_H * fit_scale
	var box_x: float = (vp.x - box_w) / 2.0
	var box_y := top_reserved
	_arena_base_pos = Vector2(box_x, box_y)
	_arena_base_scale = Vector2(fit_scale, fit_scale)
	_arena_center_screen = _arena_base_pos + _arena_base_scale * Vector2(GAME_W / 2.0, GAME_H / 2.0)
	world_root.position = _arena_base_pos
	world_root.scale = _arena_base_scale
	set_meta("arena_box", Rect2(box_x, box_y, box_w, box_h))

# ------------------------------------------------------------------ BUILD UI

func _make_label(text: String, size: int, color: Color, display_font: bool = false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", Fonts.display if display_font else Fonts.body)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l

func _style_box(bg: Color, radius: int = 8, border_color: Color = Color(0,0,0,0), border_w: int = 0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.corner_radius_top_left = radius
	sb.corner_radius_top_right = radius
	sb.corner_radius_bottom_left = radius
	sb.corner_radius_bottom_right = radius
	if border_w > 0:
		sb.border_color = border_color
		sb.set_border_width_all(border_w)
	return sb

func _build_ui() -> void:
	var ui := CanvasLayer.new()
	add_child(ui)

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(root)

	# top bar
	var title := _make_label("COMBO ALLEY", 20, Color("#eef1f7"), true)
	title.position = Vector2(20, 14)
	root.add_child(title)

	kos_label = _make_label("KOs 0", 16, Color("#9aa3b6"))
	kos_label.position = Vector2(20, 50)
	root.add_child(kos_label)

	coins_label = _make_label("0", 16, Color("#ffcf4d"))
	coins_label.position = Vector2(120, 50)
	root.add_child(coins_label)

	# arena overlay HUD
	player_hp_bar = ProgressBar.new()
	player_hp_bar.min_value = 0
	player_hp_bar.max_value = 100
	player_hp_bar.value = 100
	player_hp_bar.show_percentage = false
	player_hp_bar.position = Vector2(20, 100)
	player_hp_bar.size = Vector2(150, 12)
	player_hp_bar.add_theme_stylebox_override("fill", _style_box(Color("#3ddc84"), 5))
	player_hp_bar.add_theme_stylebox_override("background", _style_box(Color("#0d1018"), 5))
	root.add_child(player_hp_bar)

	enemy_hp_bar = ProgressBar.new()
	enemy_hp_bar.min_value = 0
	enemy_hp_bar.max_value = 100
	enemy_hp_bar.value = 100
	enemy_hp_bar.show_percentage = false
	enemy_hp_bar.position = Vector2(310, 100)
	enemy_hp_bar.size = Vector2(150, 12)
	enemy_hp_bar.add_theme_stylebox_override("fill", _style_box(Color("#3ddc84"), 5))
	enemy_hp_bar.add_theme_stylebox_override("background", _style_box(Color("#0d1018"), 5))
	root.add_child(enemy_hp_bar)

	enemy_name_label = _make_label("Brawler", 14, Color("#9aa3b6"))
	enemy_name_label.position = Vector2(310, 78)
	root.add_child(enemy_name_label)

	weak_chip = _make_label("weak: punch", 12, Color("#3b7cf6"))
	weak_chip.position = Vector2(310, 116)
	root.add_child(weak_chip)

	elem_chip = _make_label("Fire", 12, Color("#ff5a36"))
	elem_chip.position = Vector2(420, 116)
	root.add_child(elem_chip)

	# stamina pips
	var pip_row := HBoxContainer.new()
	pip_row.position = Vector2(150, 148)
	pip_row.add_theme_constant_override("separation", 4)
	root.add_child(pip_row)
	for i in Constants.STAMINA_MAX:
		var pip := ColorRect.new()
		pip.custom_minimum_size = Vector2(14, 20)
		pip.color = Color("#ffcf4d")
		pip_row.add_child(pip)
		stamina_pips.append(pip)

	# combo track
	combo_track = HBoxContainer.new()
	combo_track.position = Vector2(150, 180)
	combo_track.add_theme_constant_override("separation", 6)
	root.add_child(combo_track)

	center_banner = _make_label("", 28, Color("#ffcf4d"), true)
	center_banner.position = Vector2(90, 240)
	center_banner.visible = false
	root.add_child(center_banner)

	tip_label = _make_label("Weak side takes bonus damage. Land a full combo for a big payoff.", 13, Color("#9aa3b6"))
	tip_label.position = Vector2(30, 470)
	tip_label.custom_minimum_size = Vector2(400, 40)
	tip_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	tip_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(tip_label)

	# incoming-attack block prompt
	incoming_panel = Control.new()
	incoming_panel.position = Vector2(140, 160)
	incoming_panel.visible = false
	root.add_child(incoming_panel)
	var incoming_word := _make_label("BLOCK!", 20, Color("#08101f"), true)
	incoming_word.add_theme_stylebox_override("normal", _style_box(Color("#ffcf4d"), 10))
	incoming_word.position = Vector2(0, 0)
	incoming_panel.add_child(incoming_word)
	var incoming_track := ColorRect.new()
	incoming_track.color = Color("#0d1018")
	incoming_track.position = Vector2(0, 40)
	incoming_track.size = Vector2(104, 6)
	incoming_panel.add_child(incoming_track)
	incoming_fill = ColorRect.new()
	incoming_fill.color = Color("#eef1f7")
	incoming_fill.position = Vector2(0, 40)
	incoming_fill.size = Vector2(104, 6)
	incoming_panel.add_child(incoming_fill)

	# block button (wide bar)
	btn_block = Button.new()
	btn_block.text = "BLOCK"
	btn_block.position = Vector2(20, 560)
	btn_block.size = Vector2(440, 90)
	btn_block.add_theme_stylebox_override("normal", _style_box(Color("#2b3242"), 16))
	btn_block.add_theme_font_override("font", Fonts.display)
	btn_block.add_theme_font_size_override("font_size", 20)
	btn_block.mouse_filter = Control.MOUSE_FILTER_STOP
	btn_block.button_down.connect(_on_block_pressed)
	root.add_child(btn_block)

	# punch / kick circular buttons
	btn_punch = Button.new()
	btn_punch.text = "PUNCH"
	btn_punch.position = Vector2(30, 670)
	btn_punch.size = Vector2(150, 150)
	btn_punch.add_theme_stylebox_override("normal", _style_box(Color("#3b7cf6"), 75))
	btn_punch.add_theme_font_override("font", Fonts.display)
	btn_punch.add_theme_font_size_override("font_size", 15)
	btn_punch.mouse_filter = Control.MOUSE_FILTER_STOP
	btn_punch.button_down.connect(func(): _try_input("punch"))
	root.add_child(btn_punch)

	btn_kick = Button.new()
	btn_kick.text = "KICK"
	btn_kick.position = Vector2(300, 670)
	btn_kick.size = Vector2(150, 150)
	btn_kick.add_theme_stylebox_override("normal", _style_box(Color("#ff7a29"), 75))
	btn_kick.add_theme_font_override("font", Fonts.display)
	btn_kick.add_theme_font_size_override("font_size", 15)
	btn_kick.mouse_filter = Control.MOUSE_FILTER_STOP
	btn_kick.button_down.connect(func(): _try_input("kick"))
	root.add_child(btn_kick)

	_layout_world()

func _on_viewport_resized() -> void:
	_layout_world()

# --------------------------------------------------------------- HUD HELPERS

func _update_player_bar() -> void:
	player_hp_bar.value = maxf(0.0, player_hp / player_max_hp * 100.0)

func _update_enemy_bar() -> void:
	enemy_hp_bar.value = maxf(0.0, enemy.hp / enemy.max_hp * 100.0)

func _update_coins_ui() -> void:
	coins_label.text = str(coins)

func _add_coins(n: int) -> void:
	if n <= 0:
		return
	coins += n
	_save_coins()
	_update_coins_ui()

func _update_stamina_ui() -> void:
	for i in stamina_pips.size():
		var amt: float = clampf(stamina - i, 0.0, 1.0)
		stamina_pips[i].color = Color("#ffcf4d") if amt > 0.5 else Color("#3a3f4d")
	var can_act: bool = int(stamina) >= 1 and knocked_down_t <= 0.0
	btn_punch.modulate = Color(1, 1, 1, 1) if can_act else Color(1, 1, 1, 0.4)
	btn_kick.modulate = Color(1, 1, 1, 1) if can_act else Color(1, 1, 1, 0.4)
	btn_block.modulate = Color(1, 1, 1, 1) if (knocked_down_t <= 0.0 and block_cooldown_t <= 0.0) else Color(1, 1, 1, 0.4)

func _render_combo_track() -> void:
	for c in combo_track.get_children():
		c.queue_free()
	for kind in buffer:
		var dot := ColorRect.new()
		dot.custom_minimum_size = Vector2(15, 15)
		dot.color = Color("#3b7cf6") if kind == "punch" else Color("#ff7a29")
		combo_track.add_child(dot)

func _show_banner(text: String, finish: bool, element: String = "") -> void:
	center_banner.text = text
	var col := Color("#ffcf4d") if finish else Color("#eef1f7")
	if element != "":
		col = Constants.ELEMENTS[element].color
	center_banner.add_theme_color_override("font_color", col)
	center_banner.visible = true
	banner_timer = 1.0 if finish else 0.5

func _show_incoming() -> void:
	incoming_fill.size.x = 104.0
	incoming_panel.visible = true
	btn_block.add_theme_stylebox_override("normal", _style_box(Color("#ffcf4d"), 16))

func _hide_incoming() -> void:
	incoming_panel.visible = false
	btn_block.add_theme_stylebox_override("normal", _style_box(Color("#2b3242"), 16))

# ------------------------------------------------------------------- ENEMIES

func _spawn_enemy() -> void:
	enemy.spawn(enemy_index)
	enemy_index += 1
	enemy.impair_col = Color("#9aa3b6")
	enemy_attack = {}
	_hide_incoming()
	enemy_name_label.text = enemy.def.name
	weak_chip.text = "weak: " + enemy.def.weak
	weak_chip.add_theme_color_override("font_color", Color("#3b7cf6") if enemy.def.weak == "punch" else Color("#ff7a29"))
	var ew: String = enemy.def.element_weak
	elem_chip.text = Constants.ELEMENTS[ew].name
	elem_chip.add_theme_color_override("font_color", Constants.ELEMENTS[ew].color)
	_update_enemy_bar()

func _on_enemy_defeated_changed() -> void:
	pass # handled inline where damage is applied

func _on_enemy_bounced(kb_x: float) -> void:
	var pos := Vector2(ENEMY_BASE_X + kb_x, ENEMY_BASE_Y + 30.0)
	vfx.add_particles(pos, Color(0.56, 0.635, 0.788, 1.0), 9, 90.0)
	vfx.add_impact_flash(pos, Color(0.75, 0.8, 0.9, 1.0), false)

# ----------------------------------------------------------------- COMBAT

func _anim_duration(kind: String, completed: Dictionary) -> float:
	if not completed.is_empty():
		return completed.anim_dur
	return 0.16 if kind == "punch" else 0.20

func _try_input(kind: String) -> void:
	if enemy.ko_t > 0.0:
		return
	if knocked_down_t > 0.0:
		return
	if player.anim_type != "" and player.anim_t < 0.12:
		return
	if int(stamina) < 1:
		_deny_press(kind)
		return

	stamina -= 1.0
	_update_stamina_ui()

	var now := Time.get_ticks_msec() / 1000.0
	var within_window := (now - last_input_time) <= Constants.COMBO_INPUT_WINDOW
	last_input_time = now

	var attempt: Array = (buffer + [kind]) if within_window else [kind]
	var completed := Constants.find_combo(attempt)

	if not completed.is_empty():
		buffer = []
	elif within_window and Constants.is_prefix_of_any(attempt):
		buffer = attempt
	else:
		buffer = [kind] if Constants.is_prefix_of_any([kind]) else []
	_render_combo_track()

	player.play_attack(kind, completed.id if not completed.is_empty() else "", _anim_duration(kind, completed))

	_apply_hit(kind, completed)

	if enemy.defeated and enemy.ko_t == 0.0 and int(stamina) < 1:
		_finalize_ko(not completed.is_empty())

func _deny_press(kind: String) -> void:
	var btn := btn_punch if kind == "punch" else btn_kick
	var tw := create_tween()
	tw.tween_property(btn, "position:x", btn.position.x - 4, 0.05)
	tw.tween_property(btn, "position:x", btn.position.x + 4, 0.05)
	tw.tween_property(btn, "position:x", btn.position.x, 0.05)

func _trigger_hit_stop(sec: float) -> void:
	hit_stop_t = maxf(hit_stop_t, sec)

func _trigger_cam_punch(amt: float) -> void:
	cam_punch = maxf(cam_punch, amt)

func _apply_elemental_status(element: String, pos: Vector2) -> void:
	vfx.trigger_element_flash(Constants.ELEMENTS[element].color)
	_trigger_cam_punch(0.1)
	_trigger_hit_stop(0.09)

	if element == "fire":
		enemy.burn_t = 2.0
		enemy.burn_tick = 0.5
		vfx.add_flame_particles(pos + Vector2(0, -10), 26)
		vfx.add_particles(pos, Constants.ELEMENTS.fire.color, 10, 60.0)
	elif element == "ice":
		enemy.impair_t = maxf(enemy.impair_t, 1.1)
		enemy.impair_col = Constants.ELEMENTS.ice.color
		enemy.frozen_t = 1.1
		enemy.atk_timer += 1.2
		vfx.add_frost_cracks(pos, Constants.ELEMENTS.ice.color)
		vfx.add_particles(pos, Constants.ELEMENTS.ice.color, 18, 140.0, "shard")
	elif element == "shock":
		if not enemy_attack.is_empty():
			_cancel_enemy_attack()
		enemy.impair_t = maxf(enemy.impair_t, 0.55)
		enemy.impair_col = Constants.ELEMENTS.shock.color
		enemy.jitter_t = 0.4
		vfx.add_lightning(PLAYER_POS, pos, Constants.ELEMENTS.shock.color)
		vfx.add_particles(pos, Constants.ELEMENTS.shock.color, 16, 220.0, "spark")

	vfx.add_particles(pos, Constants.ELEMENTS[element].glow, 14, 130.0)

func _apply_hit(kind: String, completed: Dictionary) -> void:
	var base := 8.0 if kind == "punch" else 9.5
	var mult := 1.0
	var is_weak: bool = enemy.def.weak == kind
	mult *= 1.55 if is_weak else 0.55
	if not completed.is_empty():
		mult *= completed.mult

	var element: String = completed.element if not completed.is_empty() else ""
	var is_elem_weak: bool = element != "" and enemy.def.element_weak == element
	if is_elem_weak:
		mult *= 1.5

	var dmg := roundi(base * mult)
	enemy.take_damage(dmg)
	enemy.hit_flash = 0.18
	enemy.shake_x = (6.0 if kind == "punch" else -6.0) * (1.8 if not completed.is_empty() else 1.0)
	enemy.shake_y = (5.0 if kind == "kick" else 0.0) + (4.0 if not completed.is_empty() else 0.0)
	enemy.set_impact_squash(1.0 if not completed.is_empty() else (0.6 if is_weak else 0.35))
	_update_enemy_bar()

	shake = maxf(shake, 10.0 if not completed.is_empty() else (5.0 if is_weak else 2.5))
	_trigger_hit_stop(0.055 if not completed.is_empty() else (0.03 if is_weak else 0.015))
	if not completed.is_empty():
		_trigger_cam_punch(0.05 if element != "" else 0.035)

	var force_mult := (1.25 if is_weak else 1.0) * (1.2 if is_elem_weak else 1.0)
	var base_kb: Dictionary = completed.kb if not completed.is_empty() else Constants.NORMAL_KB
	enemy.apply_knockback({
		"vx": base_kb.vx * force_mult, "vy": base_kb.vy * force_mult,
		"vrot": base_kb.vrot, "bounces": base_kb.bounces, "friction": base_kb.friction,
	})

	var pos := Vector2(ENEMY_BASE_X + enemy.kb_x, ENEMY_BASE_Y + enemy.kb_y)
	var color := Color("#3b7cf6") if kind == "punch" else Color("#ff7a29")
	var floater_color := color
	if element != "":
		floater_color = Constants.ELEMENTS[element].color
	elif not completed.is_empty():
		floater_color = Color("#ffcf4d")
	elif is_weak:
		floater_color = Color("#ffcf4d")

	var name_prefix: String = (completed.name + " ") if not completed.is_empty() else ""
	var label: String = name_prefix + "-" + str(dmg)
	vfx.add_floater(pos + Vector2(randf() * 16.0 - 8.0, -10.0), label, floater_color, not completed.is_empty() or is_weak)
	var burst_color := floater_color if (element != "" or not completed.is_empty()) else color
	vfx.add_particles(pos, burst_color, (20 if element != "" else 16) if not completed.is_empty() else (11 if is_weak else 6))

	# Every solid hit gets a sharp white starburst at the point of contact;
	# elemental hits additionally get a bigger, more graphic shard burst.
	var impact_color: Color = Constants.ELEMENTS[element].color if element != "" else Color("#eef1f7")
	vfx.add_impact_flash(pos, impact_color, not completed.is_empty() or is_weak)
	if element != "":
		vfx.add_shatter_burst(pos, Constants.ELEMENTS[element].color)

	if not completed.is_empty():
		_show_banner(completed.name + "!", true, element)
	if element != "":
		_apply_elemental_status(element, pos)
	if not completed.is_empty():
		_add_coins(12 if element != "" else 9)
	tip_shown = true

# ------------------------------------------------------------ ENEMY ATTACKS

func _start_enemy_attack() -> void:
	var kind := "punch" if randf() < 0.5 else "kick"
	enemy_attack = { "type": kind, "t": 0.0 }
	_show_incoming()

func _cancel_enemy_attack() -> void:
	_hide_incoming()
	enemy_attack = {}

func _resolve_enemy_attack(tier: String) -> void:
	var atk_type: String = enemy_attack.type
	_hide_incoming()
	enemy_attack = {}
	enemy.clear_windup()
	enemy.play_attack(atk_type, "", 0.16)
	enemy.atk_timer = Constants.ATTACK_MIN_GAP + randf() * (Constants.ATTACK_MAX_GAP - Constants.ATTACK_MIN_GAP)

	if tier == "perfect":
		enemy.take_damage(Constants.COUNTER_DMG)
		enemy.hit_flash = 0.18
		enemy.impair_t = Constants.ENEMY_STUN
		enemy.impair_col = Color("#9aa3b6")
		_update_enemy_bar()
		_show_banner("COUNTER!", true)
		vfx.add_particles(PLAYER_POS, Color("#3ddc84"), 16)
		vfx.add_impact_flash(PLAYER_POS + Vector2(0, -10), Color("#ffcf4d"), true)
		# The "big deal" callout: the number stamps in three times, stacked,
		# ringed with sparkles — distinct from a normal damage floater.
		vfx.set_counter_pop("-" + str(Constants.COUNTER_DMG), PLAYER_POS + Vector2(0, -10), Color("#ffcf4d"))
		vfx.set_block_flash(Color("#ffcf4d"), 0.32, true)
		_trigger_hit_stop(0.09)
		_trigger_cam_punch(0.08)
		shake = maxf(shake, 9.0)
		_add_coins(5)
		last_input_time = Time.get_ticks_msec() / 1000.0
	elif tier == "early":
		var early_dmg := roundi(enemy.def.atk * Constants.EARLY_DMG_MULT)
		player_hp = maxf(0.0, player_hp - early_dmg)
		_update_player_bar()
		player_hit_flash_t = 0.16
		shake = maxf(shake, 4.0)
		vfx.add_floater(PLAYER_POS, "-" + str(early_dmg), Color("#ef4444"), false)
		_show_banner("BLOCKED", false)
		var flash_col := Color("#3b7cf6") if atk_type == "punch" else Color("#ff7a29")
		vfx.set_block_flash(flash_col, 0.26, false)
		buffer = []
		_render_combo_track()
		if player_hp <= 0.0:
			_show_banner("KNOCKED DOWN", false)
			knocked_down_t = 0.0001
	else:
		var dmg: int = enemy.def.atk
		player_hp = maxf(0.0, player_hp - dmg)
		_update_player_bar()
		player_hit_flash_t = 0.28
		shake = maxf(shake, 7.0)
		_trigger_hit_stop(0.04)
		vfx.add_floater(PLAYER_POS, "-" + str(dmg), Color("#ef4444"), true)
		buffer = []
		_render_combo_track()
		if player_hp <= 0.0:
			_show_banner("KNOCKED DOWN", false)
			knocked_down_t = 0.0001

func _deny_block() -> void:
	var tw := create_tween()
	tw.tween_property(btn_block, "position:x", btn_block.position.x - 4, 0.05)
	tw.tween_property(btn_block, "position:x", btn_block.position.x + 4, 0.05)
	tw.tween_property(btn_block, "position:x", btn_block.position.x, 0.05)

func _try_block() -> void:
	if knocked_down_t > 0.0:
		return
	if block_cooldown_t > 0.0:
		_deny_block()
		return
	block_cooldown_t = Constants.BLOCK_COOLDOWN
	_update_stamina_ui()
	if enemy_attack.is_empty():
		_deny_block()
		vfx.set_block_flash(Color("#9aa3b6"), 0.18, false)
		return
	_resolve_enemy_attack("perfect" if enemy_attack.t >= Constants.PERFECT_ZONE_START else "early")

func _on_block_pressed() -> void:
	_try_block()

func _finalize_ko(already_bannered: bool) -> void:
	enemy.ko_t = 0.001
	enemy.ko_fade_t = 0.0
	ko_count += 1
	kos_label.text = "KOs " + str(ko_count)
	shake = maxf(shake, 8.0)
	_trigger_cam_punch(0.05)
	var ko_bounty := 14 + roundi(enemy.max_hp / 5.0)
	_add_coins(ko_bounty)
	if not enemy.kb_active or Vector2(enemy.kb_vx, enemy.kb_vy).length() < 90.0:
		enemy.apply_knockback({ "vx": 120.0, "vy": -170.0, "vrot": 3.5, "bounces": 1, "friction": 0.8 })
	if not already_bannered:
		_show_banner("K.O.!", false)
	if ko_count % Constants.STAGE_SIZE == 0:
		var stage_bonus := 120 + (ko_count / Constants.STAGE_SIZE - 1) * 30
		get_tree().create_timer(0.55).timeout.connect(func():
			_add_coins(stage_bonus)
			_show_banner("STAGE CLEAR +" + str(stage_bonus), true)
		)

# ------------------------------------------------------------------- INPUT

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_Z, KEY_J:
				_try_input("punch")
			KEY_X, KEY_K:
				_try_input("kick")
			KEY_SPACE, KEY_L:
				_try_block()

# -------------------------------------------------------------------- LOOP

func _process(delta_raw: float) -> void:
	var delta: float
	if hit_stop_t > 0.0:
		hit_stop_t = maxf(0.0, hit_stop_t - delta_raw)
		delta = 0.0
	else:
		delta = delta_raw
	elapsed += delta_raw

	if player.anim_type != "":
		pass # Fighter._process already advances its own anim_t

	if cam_punch > 0.0:
		cam_punch = maxf(0.0, cam_punch - delta * 4.0)

	var juggling := enemy.defeated and enemy.ko_t == 0.0
	if not juggling and stamina < Constants.STAMINA_MAX:
		stamina = minf(Constants.STAMINA_MAX, stamina + Constants.STAMINA_REGEN * delta)

	if block_cooldown_t > 0.0:
		block_cooldown_t = maxf(0.0, block_cooldown_t - delta)

	if player_hit_flash_t > 0.0:
		player_hit_flash_t = maxf(0.0, player_hit_flash_t - delta * 2.2)
	vfx.player_hit_flash_t = player_hit_flash_t

	if knocked_down_t > 0.0:
		knocked_down_t += delta
		if knocked_down_t > Constants.KNOCKDOWN_RECOVER:
			knocked_down_t = 0.0
			player_hp = player_max_hp
			_update_player_bar()

	_update_stamina_ui()

	var now := Time.get_ticks_msec() / 1000.0
	var idle_too_long := (now - last_input_time) > Constants.COMBO_INPUT_WINDOW
	if buffer.size() > 0 and idle_too_long:
		buffer = []
		_render_combo_track()
	if enemy.defeated and enemy.ko_t == 0.0 and idle_too_long:
		_finalize_ko(false)

	if enemy.ko_t > 0.0:
		enemy.ko_t += delta
		if not enemy.kb_active or enemy.ko_t > 2.4:
			enemy.ko_fade_t += delta
			if enemy.ko_fade_t > 0.4:
				_spawn_enemy()
	elif enemy.defeated:
		if not enemy_attack.is_empty():
			_cancel_enemy_attack()
	elif enemy.impair_t > 0.0:
		enemy.impair_t -= delta
	elif not enemy_attack.is_empty():
		enemy_attack.t += delta
		var pct: float = clampf(100.0 - (enemy_attack.t / Constants.ATTACK_TELEGRAPH) * 100.0, 0.0, 100.0)
		incoming_fill.size.x = 104.0 * pct / 100.0
		incoming_fill.color = Color("#ffcf4d") if enemy_attack.t >= Constants.PERFECT_ZONE_START else Color("#eef1f7")
		if enemy_attack.t >= Constants.ATTACK_TELEGRAPH:
			_resolve_enemy_attack("miss")
	else:
		enemy.atk_timer -= delta
		if enemy.atk_timer <= 0.0:
			_start_enemy_attack()

	var shake_ref := [shake]
	enemy.update_physics(delta, shake_ref)
	shake = shake_ref[0]

	if enemy.ko_t == 0.0 and enemy.burn_t > 0.0:
		enemy.burn_t -= delta
		enemy.burn_tick -= delta
		if enemy.burn_tick <= 0.0:
			enemy.burn_tick += 0.5
			var burn_dmg := maxi(1, roundi(enemy.max_hp * 0.02))
			enemy.take_damage(burn_dmg)
			_update_enemy_bar()
			var pos := Vector2(ENEMY_BASE_X + enemy.kb_x, ENEMY_BASE_Y - 12 + enemy.kb_y)
			vfx.add_floater(pos + Vector2(randf() * 10.0 - 5.0, 0), "-" + str(burn_dmg), Constants.ELEMENTS.fire.color, false)
			vfx.add_particles(pos, Constants.ELEMENTS.fire.color, 4, 50.0)

	if shake > 0.0:
		shake = maxf(0.0, shake - delta * 40.0)

	if banner_timer > 0.0:
		banner_timer -= delta
		if banner_timer <= 0.0:
			center_banner.visible = false

	if not tip_shown:
		tip_timer -= delta
		tip_label.visible = tip_timer < 4.5
		if tip_timer <= 0.0:
			tip_shown = true
			tip_label.visible = false
	else:
		tip_label.visible = false

	vfx.tick(delta)

	# telegraph ring feeds into the enemy fighter each frame; the strike
	# animation itself is driven by Fighter's own play_attack() timer.
	if not enemy_attack.is_empty():
		var col := Color("#3b7cf6") if enemy_attack.type == "punch" else Color("#ff7a29")
		enemy.telegraph_color = col
		enemy.set_windup(enemy_attack.type, clampf(enemy_attack.t / Constants.ATTACK_TELEGRAPH, 0.0, 1.0))
	else:
		enemy.telegraph_color = Color(0, 0, 0, 0)
		enemy.clear_windup()
	enemy.impair_color = enemy.impair_col if enemy.impair_t > 0.0 else Color(0, 0, 0, 0)
	enemy.flash_white = enemy.hit_flash > 0.0
	player.flash_white = player_hit_flash_t > 0.12

	var jitter := (randf() * 2.0 - 1.0) * 5.0 if enemy.jitter_t > 0.0 else 0.0
	enemy.base_position = Vector2(ENEMY_BASE_X + enemy.shake_x + jitter + enemy.kb_x, ENEMY_BASE_Y + enemy.shake_y + enemy.kb_y)
	if enemy.ko_fade_t > 0.0:
		enemy.modulate.a = maxf(0.0, 1.0 - enemy.ko_fade_t / 0.4)
	else:
		enemy.modulate.a = 1.0

	background.time_elapsed = elapsed
	background.queue_redraw()

	# Apply screen-shake + camera-punch to the whole arena (background,
	# fighters, VFX all live under world_root), zooming from the arena's
	# center the same way the old canvas transform stack did.
	var s: Vector2 = _arena_base_scale * (1.0 + cam_punch)
	var shake_offset := Vector2.ZERO
	if shake > 0.1:
		shake_offset = Vector2(randf() - 0.5, randf() - 0.5) * shake * _arena_base_scale.x
	world_root.scale = s
	world_root.position = _arena_center_screen - s * Vector2(GAME_W / 2.0, GAME_H / 2.0) + shake_offset
