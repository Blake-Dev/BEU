extends Node
## Dev-only: drives a few hits then screenshots mid-VFX, to visually check
## impact flashes / shatter bursts / the counter pop without a display.

@onready var main: Node = get_node("../Main")

func _tap(kind: String) -> void:
	main._try_input(kind)
	await get_tree().create_timer(0.14).timeout

func _ready() -> void:
	await get_tree().create_timer(0.3).timeout

	await _tap("punch")
	await _tap("punch")
	await _tap("kick")
	await _tap("kick")  # completes scorchKnee (fire elemental finisher)
	var img := get_viewport().get_texture().get_image()
	img.save_png("res://screenshot_hit.png")
	print("HIT SCREENSHOT SAVED")

	await get_tree().create_timer(3.6).timeout  # let stamina fully regen

	await _tap("punch")
	await _tap("kick")
	await _tap("kick")
	main._try_input("kick")  # completes risingKnee (launcher) — capture mid-launch
	await get_tree().create_timer(0.18).timeout
	var img2 := get_viewport().get_texture().get_image()
	img2.save_png("res://screenshot_launch.png")
	print("LAUNCH SCREENSHOT SAVED")

	await get_tree().create_timer(3.6).timeout

	# Force an enemy attack window open, then perfect-block it.
	main.enemy.atk_timer = 0.0
	await get_tree().create_timer(0.05).timeout
	while main.enemy_attack.is_empty():
		await get_tree().process_frame
	while main.enemy_attack.t < Constants.PERFECT_ZONE_START + 0.05:
		await get_tree().process_frame
	main._try_block()
	await get_tree().create_timer(0.2).timeout
	var img3 := get_viewport().get_texture().get_image()
	img3.save_png("res://screenshot_counter.png")
	print("COUNTER SCREENSHOT SAVED")

	get_tree().quit()
