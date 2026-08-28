extends SceneTree
## Headless numeric debug using real wall-clock timers (process_frame count
## isn't reliable in unthrottled headless mode) to verify launch physics.

func _initialize() -> void:
	var scene: Node = load("res://scenes/Main.tscn").instantiate()
	root.add_child(scene)
	_drive.call_deferred(scene)

func _tap(main, kind: String) -> void:
	main._try_input(kind)
	await create_timer(0.14).timeout

func _drive(main: Node) -> void:
	await create_timer(0.3).timeout

	await _tap(main, "punch")
	await _tap(main, "kick")
	await _tap(main, "kick")
	print("before finisher: kb_x=%.1f kb_y=%.1f active=%s buffer=%s" % [main.enemy.kb_x, main.enemy.kb_y, main.enemy.kb_active, str(main.buffer)])
	main._try_input("kick")
	print("right after finisher tap: kb_vy=%.1f kb_vx=%.1f active=%s buffer=%s hit_stop_t=%.3f" % [main.enemy.kb_vy, main.enemy.kb_vx, main.enemy.kb_active, str(main.buffer), main.hit_stop_t])

	for i in 12:
		await create_timer(0.03).timeout
		print("t+%.2fs: kb_x=%.1f kb_y=%.1f kb_vy=%.1f active=%s bounces=%d base_pos=%s" % [(i+1)*0.03, main.enemy.kb_x, main.enemy.kb_y, main.enemy.kb_vy, main.enemy.kb_active, main.enemy.kb_bounces, str(main.enemy.base_position)])

	quit()
