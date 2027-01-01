extends Node
## The one scene in the project. Everything else is built in code and swapped in under here.

func _ready() -> void:
	Game.main = self
	Game.show_world()
