class_name U
extends RefCounted
# 通用数学/碰撞工具（移植自网页版 util.js）


static func d2(ax: float, ay: float, bx: float, by: float) -> float:
	var dx := ax - bx
	var dy := ay - by
	return dx * dx + dy * dy


static func dist(a, b) -> float:
	# a/b 可以是单位对象，也可以是裸 Vector2
	var pa: Vector2 = a if a is Vector2 else a.position
	var pb: Vector2 = b if b is Vector2 else b.position
	return pa.distance_to(pb)


static func pick(arr: Array):
	return arr[randi() % arr.size()]


static func randf_range(a: float, b: float) -> float:
	return a + randf() * (b - a)


static func irand(a: int, b: int) -> int:
	return randi_range(a, b)


# 圆形单位是否卡在墙里
static func in_wall(p: Vector2, r: float) -> bool:
	for w in Config.MAP.walls:
		var wp: Vector2 = w.pos
		var ws: Vector2 = w.size
		if p.x + r > wp.x - ws.x * 0.5 and p.x - r < wp.x + ws.x * 0.5 \
				and p.y + r > wp.y - ws.y * 0.5 and p.y - r < wp.y + ws.y * 0.5:
			return true
	return false


# 把圆形单位从墙里推出来 + 限制在世界范围内
static func resolve_walls(u) -> void:
	for w in Config.MAP.walls:
		var c: Vector2 = w.pos
		var half: Vector2 = w.size * 0.5
		var nearest := Vector2(
			clamp(u.position.x, c.x - half.x, c.x + half.x),
			clamp(u.position.y, c.y - half.y, c.y + half.y)
		)
		var d: float = u.position.distance_to(nearest)
		if d < u.radius:
			if d < 0.001:
				# 圆心在矩形内：沿最浅轴推出
				var dx: float = minf(u.position.x - (c.x - half.x), (c.x + half.x) - u.position.x)
				var dy: float = minf(u.position.y - (c.y - half.y), (c.y + half.y) - u.position.y)
				if dx < dy:
					u.position.x += dx + u.radius if u.position.x < c.x else -(dx + u.radius)
				else:
					u.position.y += dy + u.radius if u.position.y < c.y else -(dy + u.radius)
			else:
				u.position = nearest + (u.position - nearest).normalized() * u.radius
	u.position.x = clamp(u.position.x, u.radius, Config.WORLD.x - u.radius)
	u.position.y = clamp(u.position.y, u.radius, Config.WORLD.y - u.radius)


static func move_toward_pos(u, target: Vector2, dt: float, speed: float) -> float:
	var d: float = u.position.distance_to(target)
	if d <= speed * dt or d < 0.001:
		u.position = target
		return 0.0
	u.position += (target - u.position).normalized() * speed * dt
	return d - speed * dt


# 圆形单位两两分离推挤（O(n^2)，场上单位量 <100 可接受）
static func separate(units: Array) -> void:
	for i in range(units.size()):
		var a = units[i]
		for j in range(i + 1, units.size()):
			var b = units[j]
			var min_d: float = a.radius + b.radius
			var delta: Vector2 = b.position - a.position
			var d2 := delta.length_squared()
			if d2 >= min_d * min_d:
				continue
			var d: float = sqrt(d2)
			var dir: Vector2
			if d < 0.001:
				dir = Vector2.RIGHT.rotated(randf() * TAU)
				d = 0.001
			else:
				dir = delta / d
			var push := (min_d - d) * 0.5
			a.position -= dir * push
			b.position += dir * push
	# 推挤后统一贴墙修正
	for u in units:
		resolve_walls(u)


# 糖果（Dictionary，键 pos）飞向目标点，返回剩余距离
static func candy_move(c: Dictionary, target: Vector2, dt: float, speed: float) -> float:
	var d: float = c.pos.distance_to(target)
	if d <= speed * dt or d < 0.001:
		c.pos = target
		return 0.0
	c.pos = c.pos + (target - c.pos).normalized() * speed * dt
	return d - speed * dt
