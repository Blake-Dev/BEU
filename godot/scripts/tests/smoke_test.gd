extends SceneTree
## Headless smoke test: boots Main.tscn and drives it through combat inputs
## (punches, kicks, a full combo, blocking) to catch runtime errors that an
## idle run wouldn't reach. Run with:
##   godot --headless --path . --script res://scripts/tests/smoke_test.gd

func _initialize() -> void:
	var scene: Node = load("res://scenes/Main.tscn").instantiate()
	root.add_child(scene)
	_drive.call_deferred(scene)

func _drive(main: Node) -> void:
	for i in 30:
		await process_frame

	print("smoke: spamming punches/kicks")
	for i in 40:
		main._try_input("punch" if i % 2 == 0 else "kick")
		await process_frame

	print("smoke: full risingKnee combo (P,K,K,K)")
	for kind in ["punch", "kick", "kick", "kick"]:
		main._try_input(kind)
		await process_frame

	print("smoke: elemental combo scorchKnee (P,P,K,K)")
	for kind in ["punch", "punch", "kick", "kick"]:
		main._try_input(kind)
		await process_frame

	print("smoke: block spam")
	for i in 20:
		main._try_block()
		await process_frame

	print("smoke: waiting for an enemy attack + block window")
	for i in 400:
		await process_frame
		if not main.enemy_attack.is_empty():
			main._try_block()

	print("SMOKE TEST PASSED")
	quit()
