extends Node
## Dev-only: waits for the scene to settle, then captures a viewport
## screenshot to res://screenshot.png so it can be visually inspected
## without a display. Not part of the game itself.

func _ready() -> void:
	await get_tree().create_timer(0.6).timeout
	var img := get_viewport().get_texture().get_image()
	img.save_png("res://screenshot.png")
	print("SCREENSHOT SAVED")
	get_tree().quit()
