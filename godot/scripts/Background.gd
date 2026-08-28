extends Node2D
class_name ArenaBackground
## Ports drawArenaBackground() from the canvas version: sky gradient,
## a swaying skyline silhouette, a soft spotlight glow, and the floor.

const GAME_W := 340.0
const GAME_H := 480.0

var time_elapsed := 0.0

func _draw() -> void:
	# sky gradient (approximated with three flat bands, cheap + close enough)
	draw_rect(Rect2(0, 0, GAME_W, GAME_H * 0.45), Color("#1b202e"))
	draw_rect(Rect2(0, GAME_H * 0.45, GAME_W, GAME_H * 0.55), Color("#141926"))
	draw_rect(Rect2(0, GAME_H * 0.8, GAME_W, GAME_H * 0.2), Color("#0a0d15"))

	# distant skyline, gentle parallax sway
	var sway := sin(time_elapsed / 6.0) * 3.0
	var widths := [34.0, 46.0, 30.0, 52.0, 38.0]
	var bx := 0.0
	for i in widths.size():
		var bh := 60.0 + float(i % 3) * 26.0
		draw_rect(Rect2(bx + sway * 0.4, GAME_H - 70.0 - bh, widths[i], bh), Color(0.06, 0.078, 0.12, 0.35))
		bx += widths[i] + 10.0

	# soft spotlight glow behind the fighters (cheap radial via concentric rings)
	for i in range(6, 0, -1):
		var r := 190.0 * i / 6.0
		var a := 0.22 * (1.0 - float(i) / 6.0) * 0.35
		draw_circle(Vector2(168, 300), r, Color(0.35, 0.43, 0.63, a))

	draw_rect(Rect2(18, 40, 3, 90), Color(0.231, 0.486, 0.965, 0.16))
	draw_rect(Rect2(GAME_W - 21, 60, 3, 90), Color(1.0, 0.478, 0.161, 0.16))

	# floor
	draw_rect(Rect2(0, GAME_H - 70, GAME_W, 70), Color("#05070b"))
	draw_rect(Rect2(0, GAME_H - 70, GAME_W, 2), Color(0.56, 0.635, 0.788, 0.06))
