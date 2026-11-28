extends Node

## Root entry scene bootstrapping the Step 2 BattleArena prototype.

func _ready() -> void:
	var arena := BattleArena.new()
	arena.name = "BattleArena"
	add_child(arena)
