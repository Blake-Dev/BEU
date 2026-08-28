extends Node2D
class_name VFXLayer
## Ports the canvas particle/floater/bolt/crack/flash systems. Draws in the
## same local game-space as the fighters (this node sits under the same
## shake/cam-punch transform in Main).

var particles: Array = []   # {pos, vel, life, age, color, r, shape, rot}
var floaters: Array = []    # {pos, text, color, t, big}
var bolts: Array = []       # {p1, p2, color, t, life}
var cracks: Array = []      # {pos, color, t, life, angles}

var impacts: Array = []     # {pos, color, t, life, big, rot}
var shatters: Array = []    # {pos, color, t, life, rot}
var counter_pop: Dictionary = {}  # {text, pos, t, life, color}

var block_flash: Dictionary = {}
var player_hit_flash_t := 0.0
var element_flash_t := 0.0
var element_flash_color := Color.WHITE

var _font: Font

func _ready() -> void:
	_font = Fonts.display

func add_particles(pos: Vector2, color: Color, n: int, spread: float = 90.0, shape: String = "circle") -> void:
	for i in n:
		var a := randf() * TAU
		var sp := 40.0 + randf() * spread
		particles.append({
			"pos": pos + Vector2(randf() * 14.0 - 7.0 if shape == "flame" else 0.0, 0.0),
			"vel": Vector2(cos(a) * sp * (0.35 if shape == "flame" else 1.0), sin(a) * sp - (40.0 if shape == "flame" else 30.0)),
			"life": 0.35 + randf() * 0.25,
			"age": 0.0,
			"color": color,
			"r": 1.8 + randf() * 1.6,
			"shape": shape,
			"rot": randf() * PI,
		})

func add_flame_particles(pos: Vector2, n: int) -> void:
	for i in n:
		var a := -PI / 2.0 + (randf() * 1.4 - 0.7)
		var sp := 50.0 + randf() * 70.0
		particles.append({
			"pos": pos + Vector2(randf() * 14.0 - 7.0, 0.0),
			"vel": Vector2(cos(a) * sp * 0.35, sin(a) * sp - 40.0),
			"life": 0.3 + randf() * 0.3,
			"age": 0.0,
			"color": Constants.ELEMENTS.fire.color if randf() < 0.5 else Constants.ELEMENTS.fire.glow,
			"r": 2.5 + randf() * 2.5,
			"shape": "flame",
			"rot": 0.0,
		})

func add_floater(pos: Vector2, text: String, color: Color, big: bool) -> void:
	floaters.append({ "pos": pos, "text": text, "color": color, "t": 0.0, "big": big })

func add_lightning(p1: Vector2, p2: Vector2, color: Color) -> void:
	bolts.append({ "p1": p1, "p2": p2, "color": color, "t": 0.0, "life": 0.22 })

func add_frost_cracks(pos: Vector2, color: Color) -> void:
	var angles := []
	var n := 6 + randi() % 3
	for i in n:
		angles.append(randf() * TAU)
	cracks.append({ "pos": pos, "color": color, "t": 0.0, "life": 0.4, "angles": angles })

func trigger_element_flash(color: Color) -> void:
	element_flash_t = 0.3
	element_flash_color = color

## A sharp radiating starburst at the moment of contact — the "chonk" flash
## every solid hit deserves, not just a particle puff.
func add_impact_flash(pos: Vector2, color: Color, big: bool = false) -> void:
	impacts.append({ "pos": pos, "color": color, "t": 0.0, "life": 0.26 if big else 0.16, "big": big, "rot": randf() * TAU })

## A bigger, more graphic shard burst for elemental hits — the "pre-drawn
## shatter sprite" look, procedural instead of an actual sprite asset.
func add_shatter_burst(pos: Vector2, color: Color) -> void:
	shatters.append({ "pos": pos, "color": color, "t": 0.0, "life": 0.5, "rot": randf() * TAU })

## The perfect-counter "big deal" callout: the number stamps in three times
## with a slight stagger + stack offset, ringed with sparkle twinkles.
func set_counter_pop(text: String, pos: Vector2, color: Color = Color("#ffcf4d")) -> void:
	counter_pop = { "text": text, "pos": pos, "t": 0.0, "life": 1.1, "color": color }
	for i in 18:
		var a := randf() * TAU
		var d := 20.0 + randf() * 55.0
		particles.append({
			"pos": pos + Vector2(cos(a), sin(a)) * d * 0.25,
			"vel": Vector2(cos(a), sin(a)) * (25.0 + randf() * 45.0),
			"life": 0.7 + randf() * 0.4,
			"age": 0.0,
			"color": color,
			"r": 1.6 + randf() * 1.8,
			"shape": "twinkle",
			"rot": 0.0,
		})

func set_block_flash(color: Color, dur: float, perfect: bool) -> void:
	block_flash = { "color": color, "t": 0.0, "dur": dur, "perfect": perfect }

func tick(delta: float) -> void:
	for i in range(particles.size() - 1, -1, -1):
		var p = particles[i]
		p.age += delta
		if p.age > p.life:
			particles.remove_at(i)
			continue
		p.pos += p.vel * delta
		p.vel.y += 220.0 * delta

	for i in range(floaters.size() - 1, -1, -1):
		floaters[i].t += delta
		if floaters[i].t > 0.7:
			floaters.remove_at(i)

	for i in range(bolts.size() - 1, -1, -1):
		bolts[i].t += delta
		if bolts[i].t > bolts[i].life:
			bolts.remove_at(i)

	for i in range(cracks.size() - 1, -1, -1):
		cracks[i].t += delta
		if cracks[i].t > cracks[i].life:
			cracks.remove_at(i)

	for i in range(impacts.size() - 1, -1, -1):
		impacts[i].t += delta
		if impacts[i].t > impacts[i].life:
			impacts.remove_at(i)

	for i in range(shatters.size() - 1, -1, -1):
		shatters[i].t += delta
		if shatters[i].t > shatters[i].life:
			shatters.remove_at(i)

	if not counter_pop.is_empty():
		counter_pop.t += delta
		if counter_pop.t > counter_pop.life:
			counter_pop = {}

	if not block_flash.is_empty():
		block_flash.t += delta
		if block_flash.t > block_flash.dur:
			block_flash = {}

	if player_hit_flash_t > 0.0:
		player_hit_flash_t = maxf(0.0, player_hit_flash_t - delta * 2.2)
	if element_flash_t > 0.0:
		element_flash_t = maxf(0.0, element_flash_t - delta * 3.5)

	queue_redraw()

func _draw() -> void:
	for bolt in bolts:
		var ba: float = maxf(0.0, 1.0 - bolt.t / bolt.life)
		var col: Color = bolt.color
		col.a = ba
		var segs := 6
		var d: Vector2 = (bolt.p2 - bolt.p1) / float(segs)
		var pts := PackedVector2Array()
		pts.append(bolt.p1)
		for s in range(1, segs):
			pts.append(bolt.p1 + d * s + Vector2(randf() * 14.0 - 7.0, randf() * 10.0 - 5.0))
		pts.append(bolt.p2)
		for s in range(pts.size() - 1):
			draw_line(pts[s], pts[s + 1], col, 2.5)

	for crack in cracks:
		var cp: float = crack.t / crack.life
		var calpha: float = maxf(0.0, 1.0 - cp)
		var clen: float = 6.0 + cp * 24.0
		var col: Color = crack.color
		col.a = calpha
		for ang in crack.angles:
			draw_line(crack.pos, crack.pos + Vector2(cos(ang), sin(ang)) * clen, col, 1.6)

	if element_flash_t > 0.0:
		var alpha := minf(0.45, element_flash_t)
		var col := element_flash_color
		col.a = alpha * 0.5
		draw_rect(Rect2(-40, -100, 560, 700), col)

	for burst in shatters:
		var bp: float = burst.t / burst.life
		var grow: float = minf(1.0, bp / 0.25)
		var fade: float = 1.0 - clampf((bp - 0.35) / 0.65, 0.0, 1.0)
		_draw_spike_burst(burst.pos, 12, burst.color, fade * 0.85, 20.0 + grow * 120.0, 10.0, burst.rot)
		_draw_spike_burst(burst.pos, 12, Color(1, 1, 1, 1), fade * 0.5, 10.0 + grow * 70.0, 5.0, burst.rot + 0.26)

	for impact in impacts:
		var ip: float = impact.t / impact.life
		var grow: float = minf(1.0, ip / 0.35)
		var fade: float = 1.0 - clampf((ip - 0.3) / 0.7, 0.0, 1.0)
		var n: int = 10 if impact.big else 7
		var len: float = (16.0 if impact.big else 9.0) * grow
		_draw_spike_burst(impact.pos, n, impact.color, fade, len, 2.6 if impact.big else 1.8, impact.rot)

	if not block_flash.is_empty():
		var bfp: float = block_flash.t / block_flash.dur
		var fade: float = maxf(0.0, 1.0 - bfp)
		var perfect: bool = block_flash.perfect
		var r: float = 28.0 + bfp * (24.0 if perfect else 14.0)
		var col: Color = block_flash.color
		col.a = fade * (0.35 if perfect else 0.22)
		var pts := PackedVector2Array()
		pts.append(Vector2(140, 312))
		for i in 13:
			var a := -0.95 + 1.9 * i / 12.0
			pts.append(Vector2(140, 312) + Vector2(cos(a), sin(a)) * r)
		draw_colored_polygon(pts, col)
		col.a = fade * (0.9 if perfect else 0.75)
		for i in 12:
			var a1 := -0.95 + 1.9 * i / 12.0
			var a2 := -0.95 + 1.9 * (i + 1) / 12.0
			var lw: float = 5.0 if perfect else 3.5
			draw_line(Vector2(140, 312) + Vector2(cos(a1), sin(a1)) * r, Vector2(140, 312) + Vector2(cos(a2), sin(a2)) * r, col, lw)

	for p in particles:
		var a: float = maxf(0.0, 1.0 - p.age / p.life)
		var col: Color = p.color
		col.a = a
		match p.shape:
			"flame":
				var pts := PackedVector2Array()
				for i in 10:
					var ang := TAU * i / 10.0
					pts.append(p.pos + Vector2(cos(ang) * p.r * 0.6, sin(ang) * p.r * 1.6))
				draw_colored_polygon(pts, col)
			"shard":
				var rot: float = p.rot + p.age * 4.0
				var pts := PackedVector2Array([
					Vector2(0, -p.r * 1.8), Vector2(p.r, 0), Vector2(0, p.r * 1.8), Vector2(-p.r, 0)
				])
				var rotated := PackedVector2Array()
				for pt in pts:
					rotated.append(p.pos + pt.rotated(rot))
				draw_colored_polygon(rotated, col)
			"spark":
				draw_line(p.pos, p.pos - p.vel * 0.05, col, 1.8)
			"twinkle":
				var rr: float = p.r * 2.4
				var pts := PackedVector2Array([
					p.pos + Vector2(0, -rr), p.pos + Vector2(rr * 0.22, -rr * 0.22),
					p.pos + Vector2(rr, 0), p.pos + Vector2(rr * 0.22, rr * 0.22),
					p.pos + Vector2(0, rr), p.pos + Vector2(-rr * 0.22, rr * 0.22),
					p.pos + Vector2(-rr, 0), p.pos + Vector2(-rr * 0.22, -rr * 0.22),
				])
				draw_colored_polygon(pts, col)
			_:
				draw_circle(p.pos, p.r, col)

	for f in floaters:
		var ft: float = f.t / 0.7
		var pop: float = (ft / 0.18) if ft < 0.18 else 1.0
		var col: Color = f.color
		col.a = 1.0 - maxf(0.0, (ft - 0.5) / 0.5)
		var size := (21 if f.big else 16) * (0.7 + pop * 0.4)
		var draw_pos: Vector2 = f.pos + Vector2(0, -ft * 32.0)
		var text: String = f.text
		var text_size := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, -1, size)
		draw_string(_font, draw_pos - Vector2(text_size.x / 2.0, -size * 0.35), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)

	_draw_counter_pop()

func _draw_counter_pop() -> void:
	if counter_pop.is_empty():
		return
	var t: float = counter_pop.t
	var life: float = counter_pop.life
	var stamps := [0.0, 0.12, 0.24]
	var fade: float = 1.0 - clampf((t - (life - 0.35)) / 0.35, 0.0, 1.0)
	for i in stamps.size():
		var local_t: float = t - stamps[i]
		if local_t < 0.0:
			continue
		var pop: float = clampf(local_t / 0.14, 0.0, 1.0)
		var bounce: float = sin(pop * PI * 0.5)
		var size: float = 22.0 + bounce * 12.0
		var pos: Vector2 = counter_pop.pos + Vector2(-float(i) * 5.0, -float(i) * 22.0)
		var col: Color = counter_pop.color
		col.a = fade
		var text: String = counter_pop.text
		var text_size := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, -1, size)
		draw_string(_font, pos - Vector2(text_size.x / 2.0, -size * 0.35), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)

func _draw_spike_burst(center: Vector2, n: int, color: Color, alpha: float, length: float, width: float, rot_offset: float) -> void:
	if alpha <= 0.0 or length <= 0.0:
		return
	var col := color
	col.a = alpha
	for i in n:
		var ang: float = rot_offset + TAU * i / n
		var dir := Vector2(cos(ang), sin(ang))
		var perp := Vector2(-dir.y, dir.x)
		var base1 := center + perp * width * 0.5
		var base2 := center - perp * width * 0.5
		var tip := center + dir * length
		draw_colored_polygon(PackedVector2Array([base1, tip, base2]), col)
