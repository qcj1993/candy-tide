extends Node
# 截图测试：主菜单（作为子节点挂载，不切场景）截图后退出

var f := 0


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute("C:/tmp/godot_shots")
	add_child(load("res://scenes/main.tscn").instantiate())


func _process(_dt: float) -> void:
	f += 1
	if f == 60:
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("C:/tmp/godot_shots/menu.png")
		get_tree().quit()
