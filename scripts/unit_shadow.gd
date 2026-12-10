extends Node2D
# 单位脚下椭圆阴影（跟随单位半径，随父节点缩放）


func _draw() -> void:
	var u = get_parent()
	if u == null or not ("radius" in u):
		return
	var r: float = u.radius
	var rx := r * 0.85
	var ry := r * 0.34
	var cy := r * 0.55
	var poly := PackedVector2Array()
	for i in range(24):
		var a := TAU * float(i) / 24.0
		poly.append(Vector2(cos(a) * rx, cy + sin(a) * ry))
	draw_colored_polygon(poly, Color(0.0, 0.0, 0.0, 0.32))
