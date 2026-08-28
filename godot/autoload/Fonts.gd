extends Node
## Shared font resources — Bungee for display/impact text, Barlow Condensed
## for body/HUD text. Bundled locally (OFL-licensed, see assets/fonts) since
## there's no web font CDN to lean on outside the browser prototype.

var display: FontFile
var body: FontFile
var body_bold: FontFile

func _ready() -> void:
	display = load("res://assets/fonts/Bungee-Regular.ttf")
	body = load("res://assets/fonts/BarlowCondensed-SemiBold.ttf")
	body_bold = load("res://assets/fonts/BarlowCondensed-Bold.ttf")
