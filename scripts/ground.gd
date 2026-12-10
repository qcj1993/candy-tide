extends Node2D
# 地面：烘焙贴图地图（assets/map/ground.png，Kenney CC0 瓦片拼合）
# 注意：贴图必须存成员变量持有引用；若在 _draw 内 load，绘制后引用释放，
# 渲染时采样已释放纹理会整片显示白色（GL 兼容模式实测）


var tex: Texture2D


func _ready() -> void:
	z_index = 0
	tex = load("res://assets/map/ground.png")


func _draw() -> void:
	if tex != null:
		draw_texture(tex, Vector2.ZERO)
