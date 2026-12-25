extends TouchControls3D
## The touch controls with a program's fingers on them (fight_bot.gd). Never drawn.


func _process(_delta: float) -> void:
	pass


func tap(action: String) -> void:
	_pressed.append(action)
	_released.append(action)


func release_all() -> void:
	move = Vector2.ZERO
	held.clear()
	_pressed.clear()
	_released.clear()
