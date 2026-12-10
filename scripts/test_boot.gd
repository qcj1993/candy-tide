extends Node
# 截图测试：开局进战场（作为子节点挂载，不切场景），在指定帧截图后退出

var f := 0
var shots := {90: "C:/tmp/godot_shots/battle_90.png", 260: "C:/tmp/godot_shots/battle_260.png", 500: "C:/tmp/godot_shots/battle_500.png"}


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute("C:/tmp/godot_shots")
	Game.new_game("gale", 1.0)
	add_child(load("res://scenes/battle.tscn").instantiate())


func _process(_dt: float) -> void:
	f += 1
	if shots.has(f):
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(shots[f])
	if f >= 520:
		get_tree().quit()
