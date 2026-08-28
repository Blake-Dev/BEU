extends Fighter
class_name Enemy
## Adds HP, status effects, and the knockback projectile sim on top of Fighter.

signal defeated_changed
signal hp_changed
signal bounced(kb_x: float)

var def: Dictionary = {}
var hp: float = 0.0
var max_hp: float = 0.0
var defeated := false
var ko_t := 0.0
var ko_fade_t := 0.0

var hit_flash := 0.0
var shake_x := 0.0
var shake_y := 0.0

var impair_t := 0.0
var impair_col := Color("#9aa3b6")
var burn_t := 0.0
var burn_tick := 0.0
var frozen_t := 0.0
var jitter_t := 0.0
var stretch := 0.0
var _impact_squash := 0.0

var atk_timer := 0.0

var kb_x := 0.0
var kb_y := 0.0
var kb_vx := 0.0
var kb_vy := 0.0
var kb_rot := 0.0
var kb_vrot := 0.0
var kb_active := false
var kb_bounces := 0
var kb_friction := 0.85

func spawn(index: int) -> void:
	def = Constants.make_enemy_def(index)
	max_hp = def.max_hp
	hp = max_hp
	color = def.color
	dim = def.dim
	defeated = false
	ko_t = 0.0
	ko_fade_t = 0.0
	hit_flash = 0.0
	shake_x = 0.0
	shake_y = 0.0
	impair_t = 0.0
	burn_t = 0.0
	burn_tick = 0.0
	frozen_t = 0.0
	jitter_t = 0.0
	stretch = 0.0
	_impact_squash = 0.0
	no_shadow = true
	kb_x = 0.0; kb_y = 0.0; kb_vx = 0.0; kb_vy = 0.0
	kb_rot = 0.0; kb_vrot = 0.0; kb_active = false; kb_bounces = 0; kb_friction = 0.85
	atk_timer = Constants.ATTACK_MIN_GAP + 1.0 + randf() * (Constants.ATTACK_MAX_GAP - Constants.ATTACK_MIN_GAP)
	hp_changed.emit()

func set_impact_squash(v: float) -> void:
	_impact_squash = v

func apply_knockback(force: Dictionary, mirror: bool = false) -> void:
	kb_active = true
	var dir := -1.0 if mirror else 1.0
	kb_vx += force.vx * dir
	kb_vy += force.vy
	kb_vrot += force.vrot
	kb_bounces = maxi(kb_bounces, force.bounces)
	kb_friction = force.friction

func take_damage(amount: float) -> void:
	hp = maxf(0.0, hp - amount)
	hp_changed.emit()
	if hp <= 0.0 and not defeated:
		defeated = true
		defeated_changed.emit()

func update_physics(delta: float, shake_ref: Array) -> void:
	if hit_flash > 0.0:
		hit_flash -= delta * 4.0
	if _impact_squash > 0.0:
		_impact_squash = maxf(0.0, _impact_squash - delta * 6.0)
	if frozen_t > 0.0:
		frozen_t = maxf(0.0, frozen_t - delta)
	if jitter_t > 0.0:
		jitter_t = maxf(0.0, jitter_t - delta)
	shake_x *= 0.8
	shake_y *= 0.8

	if kb_active:
		kb_vy += Constants.KB_GRAVITY * delta
		kb_x += kb_vx * delta
		kb_y += kb_vy * delta
		kb_rot += kb_vrot * delta

		if kb_y < -260.0:
			kb_y = -260.0
			if kb_vy < 0.0:
				kb_vy *= 0.3

		if kb_x > Constants.KB_WALL_X:
			kb_x = Constants.KB_WALL_X
			kb_vx *= -0.4
			kb_vrot *= 0.6
			shake_ref[0] = maxf(shake_ref[0], 6.0)

		# The vy > 0 guard matters: a hitstop freeze-frame runs this update
		# with delta == 0 right at the instant of launch, when kb_y is still
		# exactly 0. Without it, that stationary moment reads as "landed"
		# and immediately bounces the fresh launch velocity away — burning
		# through the whole bounce budget before the enemy ever moves.
		if kb_y >= 0.0 and kb_vy > 0.0:
			kb_y = 0.0
			if absf(kb_vy) > Constants.KB_MIN_BOUNCE_VEL and kb_bounces > 0:
				kb_vy *= -0.42
				kb_vx *= 0.6
				kb_vrot *= 0.5
				kb_bounces -= 1
				shake_ref[0] = maxf(shake_ref[0], 5.0)
				bounced.emit(kb_x)
			else:
				if absf(kb_vy) > 20.0:
					bounced.emit(kb_x)
				kb_vy = 0.0
				kb_vx *= kb_friction
				kb_vrot *= 0.82
				if absf(kb_vx) < 4.0 and absf(kb_vrot) < 0.15:
					kb_active = false
					kb_vx = 0.0
					kb_vrot = 0.0

		var kb_speed := Vector2(kb_vx, kb_vy).length()
		if kb_y < -4.0 and kb_speed > 150.0:
			stretch = minf(0.55, kb_speed / 650.0)
		else:
			stretch = maxf(0.0, stretch - delta * 5.0)
	else:
		stretch = maxf(0.0, stretch - delta * 5.0)
		if absf(kb_rot) > 0.01:
			kb_rot *= 0.85
		else:
			kb_rot = 0.0

	extra_rot = kb_rot
	squash = _impact_squash - stretch
