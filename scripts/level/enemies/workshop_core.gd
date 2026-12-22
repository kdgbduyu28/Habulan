class_name WorkshopCore
extends SpiritNest
## The Workshop Core, the Buried Workshop's mini-boss: a SpiritNest that sends out tin soldiers
## instead of halimaws and opens its furnace once each wave is down.


func _init() -> void:
	kind = "workshop_core"
	body_color = Color("#c2622c")


func _make_look() -> NestLook:
	return CoreLook.new()
