extends Node
## Shared tuning data — combat timing, the combo book, and knockback profiles.
## Ported 1:1 from the HTML/Canvas prototype so the combat feel carries over.

# Attack telegraph / block timing
const ATTACK_TELEGRAPH := 0.55
const PERFECT_ZONE_START := 0.33
const EARLY_DMG_MULT := 0.4
const ATTACK_MIN_GAP := 3.2
const ATTACK_MAX_GAP := 5.5
const COUNTER_DMG := 16
const ENEMY_STUN := 0.9
const KNOCKDOWN_RECOVER := 1.0
const BLOCK_COOLDOWN := 0.7

# Stamina
const STAMINA_MAX := 6
const STAMINA_REFILL_TIME := 3.5
const STAMINA_REGEN := STAMINA_MAX / STAMINA_REFILL_TIME
const COMBO_INPUT_WINDOW := 0.65

# Currency / stages
const STAGE_SIZE := 5

# Knockback physics
const KB_GRAVITY := 1500.0
const KB_WALL_X := 92.0
const KB_MIN_BOUNCE_VEL := 70.0

const NORMAL_KB := { "vx": 95.0, "vy": -45.0, "vrot": 0.0, "bounces": 0, "friction": 0.8 }

## kb: how the enemy physically reacts on a completed combo — vx/vy launch
## velocity (px/s, vy negative = upward), vrot spin speed (rad/s), bounces =
## ground bounces before settling, friction = ground-slide decay.
const COMBOS := [
	{
		"id": "risingKnee", "seq": ["punch", "kick", "kick", "kick"],
		"name": "RISING KNEE", "mult": 1.9, "anim_dur": 0.42, "element": "",
		"kb": { "vx": 80.0, "vy": -430.0, "vrot": 6.0, "bounces": 2, "friction": 0.75 },
	},
	{
		"id": "haymaker", "seq": ["kick", "punch", "punch", "punch"],
		"name": "HAYMAKER", "mult": 1.9, "anim_dur": 0.34, "element": "",
		"kb": { "vx": 360.0, "vy": -120.0, "vrot": 5.0, "bounces": 1, "friction": 0.7 },
	},
	{
		"id": "crossKick", "seq": ["punch", "kick", "punch", "kick"],
		"name": "CROSS KICK", "mult": 1.9, "anim_dur": 0.30, "element": "",
		"kb": { "vx": 210.0, "vy": -190.0, "vrot": 11.0, "bounces": 2, "friction": 0.8 },
	},
	{
		"id": "counterJab", "seq": ["kick", "punch", "kick", "punch"],
		"name": "COUNTER JAB", "mult": 1.9, "anim_dur": 0.30, "element": "",
		"kb": { "vx": 160.0, "vy": -70.0, "vrot": 3.0, "bounces": 1, "friction": 0.85 },
	},
	{
		"id": "scorchKnee", "seq": ["punch", "punch", "kick", "kick"],
		"name": "SCORCHING KNEE", "mult": 2.0, "anim_dur": 0.40, "element": "fire",
		"kb": { "vx": 100.0, "vy": -490.0, "vrot": 8.0, "bounces": 2, "friction": 0.75 },
	},
	{
		"id": "frostCross", "seq": ["kick", "kick", "punch", "punch"],
		"name": "FROSTBITE CROSS", "mult": 2.0, "anim_dur": 0.34, "element": "ice",
		"kb": { "vx": 330.0, "vy": -100.0, "vrot": 3.0, "bounces": 0, "friction": 0.95 },
	},
	{
		"id": "shockPalm", "seq": ["punch", "kick", "kick", "punch"],
		"name": "SHOCK PALM", "mult": 2.0, "anim_dur": 0.30, "element": "shock",
		"kb": { "vx": 230.0, "vy": -150.0, "vrot": -9.0, "bounces": 1, "friction": 0.78 },
	},
]

const ELEMENTS := {
	"fire": { "name": "Fire", "color": Color("#ff5a36"), "glow": Color("#ffb37a") },
	"ice": { "name": "Ice", "color": Color("#5ad1ff"), "glow": Color("#d6f3ff") },
	"shock": { "name": "Shock", "color": Color("#ffe93a"), "glow": Color("#fff9c2") },
}

const ENEMY_BASE := [
	{ "name": "Brawler", "weak": "punch", "element_weak": "fire", "color": Color("#3b7cf6"), "dim": Color("#1c3f7a"), "hp": 60, "atk": 8 },
	{ "name": "Grappler", "weak": "kick", "element_weak": "ice", "color": Color("#ff7a29"), "dim": Color("#7a3d15"), "hp": 70, "atk": 10 },
	{ "name": "Brawler", "weak": "punch", "element_weak": "shock", "color": Color("#3b7cf6"), "dim": Color("#1c3f7a"), "hp": 85, "atk": 11 },
	{ "name": "Grappler", "weak": "kick", "element_weak": "fire", "color": Color("#ff7a29"), "dim": Color("#7a3d15"), "hp": 95, "atk": 13 },
]

static func make_enemy_def(index: int) -> Dictionary:
	var base: Dictionary = ENEMY_BASE[index % ENEMY_BASE.size()]
	var cycle := index / ENEMY_BASE.size()
	var scale := 1.0 + cycle * 0.32
	return {
		"name": base.name, "weak": base.weak, "element_weak": base.element_weak,
		"color": base.color, "dim": base.dim,
		"max_hp": roundi(base.hp * scale), "atk": roundi(base.atk * scale),
	}

static func find_combo(seq: Array) -> Dictionary:
	for c in COMBOS:
		if c.seq == seq:
			return c
	return {}

static func is_prefix_of_any(seq: Array) -> bool:
	for c in COMBOS:
		var full: Array = c.seq
		if seq.size() > full.size():
			continue
		var ok := true
		for i in seq.size():
			if full[i] != seq[i]:
				ok = false
				break
		if ok:
			return true
	return false
