extends Node2D
class_name Fighter
## Draws and poses one fighter (player or enemy). Body-part shapes are drawn
## in local space; the overall lean/hop/twist/squash is applied through this
## node's own position/rotation/scale in _process(), mirroring how the old
## canvas version composed its transform stack.

const INK := Color("#05070b")

@export var facing: int = 1
@export var no_shadow: bool = false

var base_position := Vector2.ZERO

var color: Color = Color("#5c96ff")
var dim: Color = Color("#1c3f7a")

var anim_type := ""     # "punch" | "kick" | ""
var anim_move := ""     # combo id, or "" for a plain hit
var anim_t := 0.0
var anim_dur := 0.0
var has_windup := false
var windup_type := ""
var windup_amt := 0.0

var squash := 0.0        # positive = compress, negative = stretch
var extra_rot := 0.0
var flash_white := false
var telegraph_color := Color(0, 0, 0, 0)
var impair_color := Color(0, 0, 0, 0)

var _punch_ext := 0.0
var _kick_ext := 0.0

func play_attack(kind: String, move: String, dur: float) -> void:
	anim_type = kind
	anim_move = move
	anim_t = 0.0
	anim_dur = dur
	has_windup = false

func set_windup(kind: String, amt: float) -> void:
	has_windup = true
	windup_type = kind
	windup_amt = amt

func clear_windup() -> void:
	has_windup = false

func _process(delta: float) -> void:
	if anim_type != "" and not has_windup:
		anim_t += delta
		if anim_t > (anim_dur if anim_dur > 0.0 else 0.22):
			anim_type = ""
			anim_move = ""

	var pose := _compute_pose()
	_punch_ext = pose.punch_ext
	_kick_ext = pose.kick_ext

	var sx := 1.0 + squash * 0.16
	var sy := 1.0 - squash * 0.13
	scale = Vector2(facing * sx, sy)
	rotation = pose.twist + extra_rot
	position = base_position + Vector2(pose.lean, pose.hop)

	queue_redraw()

func _compute_pose() -> Dictionary:
	var punch_ext := 0.0
	var kick_ext := 0.0
	var lean := 0.0
	var hop := 0.0
	var twist := 0.0

	if has_windup:
		var w := windup_amt * windup_amt
		if windup_type == "punch":
			punch_ext = -11.0 * w
			lean = -6.0 * w
		else:
			kick_ext = -11.0 * w
			lean = 6.0 * w
		return { "punch_ext": punch_ext, "kick_ext": kick_ext, "lean": lean, "hop": hop, "twist": twist }

	var p := 0.0
	if anim_dur > 0.0:
		p = clampf(anim_t / anim_dur, 0.0, 1.0)

	match anim_move:
		"risingKnee":
			hop = -sin(p * PI) * 24.0
			kick_ext = sin(minf(p * 1.3, 1.0) * PI) * 15.0
			lean = -sin(p * PI) * 6.0
		"haymaker":
			twist = sin(p * PI) * 0.45
			punch_ext = sin(p * PI) * 26.0
			lean = sin(p * PI) * 7.0
		"crossKick":
			kick_ext = sin(p * PI) * 21.0
			twist = sin(p * PI) * -0.3
			lean = sin(p * PI) * -5.0
		"counterJab":
			punch_ext = absf(sin(p * PI * 2.0)) * 15.0
			lean = sin(p * PI * 2.0) * 3.0
		"scorchKnee":
			hop = -sin(p * PI) * 18.0
			kick_ext = sin(p * PI) * 22.0
			twist = sin(p * PI) * 0.25
		"frostCross":
			punch_ext = sin(p * PI) * 24.0
			lean = sin(p * PI) * 5.0
			twist = sin(p * PI) * -0.35
		"shockPalm":
			punch_ext = absf(sin(p * PI * 1.6)) * 20.0
			lean = sin(p * PI * 1.6) * 4.0
		_:
			if anim_type == "punch":
				punch_ext = sin(p * PI) * 16.0
				lean = sin(p * PI) * 4.0
			elif anim_type == "kick":
				kick_ext = sin(p * PI) * 18.0
				lean = sin(p * PI) * -3.0

	return { "punch_ext": punch_ext, "kick_ext": kick_ext, "lean": lean, "hop": hop, "twist": twist }

func _draw() -> void:
	var punch_ext := _punch_ext
	var kick_ext := _kick_ext

	if not no_shadow:
		_draw_ellipse(Vector2(0, 4), 27.0 + squash * 4.0, 6.0, Color(0, 0, 0, 0.4))

	var body_color := Color(1, 1, 1) if flash_white else color
	var body_dim := Color(0.85, 0.85, 0.85) if flash_white else dim

	# motion swoosh behind a fast-extending limb
	var ext_mag: float = maxf(punch_ext, kick_ext)
	if ext_mag > 6.0 and not has_windup:
		var swoosh_alpha := minf(0.4, ext_mag / 40.0)
		draw_arc(Vector2(0, -18), 26.0, -0.5, 0.5, 12, Color(body_color.r, body_color.g, body_color.b, swoosh_alpha), 5.0)

	# torso
	_draw_rrect(Rect2(-16, -70, 32, 46), 9.0, body_dim)
	_draw_rrect_outline(Rect2(-16, -70, 32, 46), 9.0, INK, 2.0)

	# head
	draw_circle(Vector2(0, -82), 13.0, body_color)
	_draw_circle_outline(Vector2(0, -82), 13.0, INK, 2.0)
	_draw_rrect(Rect2(2, -85, 8, 4), 1.5, INK)

	# standing leg
	_draw_rrect(Rect2(-14, -6, 10, 30 + kick_ext * 0.2), 3.5, body_dim)
	_draw_rrect_outline(Rect2(-14, -6, 10, 30 + kick_ext * 0.2), 3.5, INK, 2.0)
	_draw_rrect(Rect2(-15, 20 + kick_ext * 0.2, 12, 6), 2.5, INK)

	# kicking leg
	var kick_rot := (-0.9 * (kick_ext / 18.0)) if kick_ext != 0.0 else 0.0
	draw_set_transform(Vector2(10, -6), kick_rot, Vector2(1, 1))
	_draw_rrect(Rect2(0, 0, 10, 32), 3.5, body_dim)
	_draw_rrect_outline(Rect2(0, 0, 10, 32), 3.5, INK, 2.0)
	_draw_rrect(Rect2(-1, 26, 12, 6), 2.5, INK)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1, 1))

	# punching arm + fist
	_draw_rrect(Rect2(-15, -34, 9 + punch_ext * 0.5, 10), 3.0, body_dim)
	_draw_rrect_outline(Rect2(-15, -34, 9 + punch_ext * 0.5, 10), 3.0, INK, 1.6)
	draw_circle(Vector2(-15 + punch_ext * 0.5 + 1, -29), 4.2, body_color)
	_draw_circle_outline(Vector2(-15 + punch_ext * 0.5 + 1, -29), 4.2, INK, 1.4)

	# guard arm + fist
	_draw_rrect(Rect2(6, -34, 9, 10), 3.0, body_dim)
	_draw_rrect_outline(Rect2(6, -34, 9, 10), 3.0, INK, 1.6)
	draw_circle(Vector2(15, -29), 4.0, body_color)
	_draw_circle_outline(Vector2(15, -29), 4.0, INK, 1.4)

	if telegraph_color.a > 0.0:
		var pulse := 0.55 + 0.45 * sin(Time.get_ticks_msec() / 110.0)
		var tc := telegraph_color
		tc.a = pulse
		_draw_rrect_outline(Rect2(-21, -77, 42, 60), 14.0, tc, 3.0)

	if impair_color.a > 0.0:
		var wobble := sin(Time.get_ticks_msec() / 90.0) * 3.0
		_draw_rrect(Rect2(-16 + wobble, -70, 32, 46), 9.0, impair_color)

func _draw_ellipse(center: Vector2, rx: float, ry: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 20:
		var a := TAU * i / 20.0
		pts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
	draw_colored_polygon(pts, col)

func _draw_circle_outline(center: Vector2, radius: float, col: Color, width: float) -> void:
	draw_arc(center, radius, 0.0, TAU, 20, col, width)

## A soft rounded-corner rectangle, matching the canvas roundRect look
## instead of Godot's default sharp draw_rect corners.
func _rrect_points(rect: Rect2, radius: float) -> PackedVector2Array:
	var r: float = minf(radius, minf(rect.size.x, rect.size.y) * 0.5)
	var pts := PackedVector2Array()
	var corners := [
		[Vector2(rect.position.x + rect.size.x - r, rect.position.y + r), -PI / 2.0, 0.0],
		[Vector2(rect.position.x + rect.size.x - r, rect.position.y + rect.size.y - r), 0.0, PI / 2.0],
		[Vector2(rect.position.x + r, rect.position.y + rect.size.y - r), PI / 2.0, PI],
		[Vector2(rect.position.x + r, rect.position.y + r), PI, PI * 1.5],
	]
	for c in corners:
		var center: Vector2 = c[0]
		var a0: float = c[1]
		var a1: float = c[2]
		var segs := 6
		for i in range(segs + 1):
			var a: float = lerp(a0, a1, float(i) / float(segs))
			pts.append(center + Vector2(cos(a), sin(a)) * r)
	return pts

func _draw_rrect(rect: Rect2, radius: float, col: Color) -> void:
	draw_colored_polygon(_rrect_points(rect, radius), col)

func _draw_rrect_outline(rect: Rect2, radius: float, col: Color, width: float) -> void:
	var pts := _rrect_points(rect, radius)
	pts.append(pts[0])
	draw_polyline(pts, col, width)
