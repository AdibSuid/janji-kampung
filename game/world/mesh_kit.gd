class_name MeshKit
extends RefCounted
## Original low-poly mesh construction helpers. Everything is authored locally from primitives
## with flat vertex colours (large flat facets, solid colours) so the game ships with no external 3D assets.

static var _vc_mat: StandardMaterial3D = null
static var _mat_cache: Dictionary = {}

static func col(hex: int) -> Color:
	return Color(((hex >> 16) & 0xff) / 255.0, ((hex >> 8) & 0xff) / 255.0, (hex & 0xff) / 255.0)

static func shade(c: Color, amount: float) -> Color:
	# amount < 0 darkens, > 0 lightens
	if amount >= 0.0:
		return c.lerp(Color(1, 1, 1), amount)
	return c.lerp(Color(0, 0, 0), -amount)

## Shared flat-shaded vertex-colour material used by every procedural mesh.
static func vc_material() -> StandardMaterial3D:
	if _vc_mat == null:
		_vc_mat = StandardMaterial3D.new()
		_vc_mat.vertex_color_use_as_albedo = true
		_vc_mat.vertex_color_is_srgb = true
		_vc_mat.roughness = 0.94
		_vc_mat.metallic_specular = 0.12
		_vc_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_vc_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	return _vc_mat

## Shared plain-coloured material (cached by colour + finish).
static func mat(color: Color, roughness: float = 0.9, metallic: float = 0.0, emission: float = 0.0, alpha: float = 1.0) -> StandardMaterial3D:
	var key := "%s|%.2f|%.2f|%.2f|%.2f" % [color.to_html(true), roughness, metallic, emission, alpha]
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(color.r, color.g, color.b, alpha)
	m.roughness = roughness
	m.metallic = metallic
	m.metallic_specular = 0.35
	if emission > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = emission
	if alpha < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_cache[key] = m
	return m

static var models: Dictionary = {}

static func model(parent: Node, id: String, pos: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	if not models.has(id):
		var scene: PackedScene = load("res://game/art/"+id+".glb")
		var temp := scene.instantiate()
		var source: MeshInstance3D = temp.find_children("*","MeshInstance3D")[0]
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.roughness = .75
		source.mesh.surface_set_material(0,mat)
		models[id] = source.mesh
		temp.free()
	var instance := MeshInstance3D.new()
	instance.mesh = models[id]
	instance.position = pos
	instance.visibility_range_end = 84.
	parent.add_child(instance)
	return instance

## Collision box on the world layer.
static func collider(parent: Node, pos: Vector3, size: Vector3, rot_y: float = 0.0, name: String = "Col") -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = name
	body.collision_layer = 1
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	body.position = pos
	body.rotation.y = rot_y
	parent.add_child(body)
	return body

## Cylinder collision (for trunks/poles).
static func cylinder_collider(parent: Node, pos: Vector3, radius: float, height: float, name: String = "ColCyl") -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = name
	body.collision_layer = 1
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = radius
	cyl.height = height
	shape.shape = cyl
	body.add_child(shape)
	body.position = pos
	parent.add_child(body)
	return body

static func label(parent: Node, text: String, pos: Vector3, rot_y: float = 0.0, size: int = 64, color: Color = Color(0.98, 0.95, 0.86), pixel: float = 0.006, outline: int = 10) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.position = pos
	l.rotation.y = rot_y
	l.font_size = size
	l.pixel_size = pixel
	l.modulate = color
	l.outline_size = outline
	l.outline_modulate = Color(0.12, 0.11, 0.1, 0.9)
	l.shaded = false
	l.double_sided = true
	l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	parent.add_child(l)
	return l


## Accumulates flat-shaded, vertex-coloured triangles into one mesh.
class MB:
	var st := SurfaceTool.new()
	var xf := Transform3D.IDENTITY
	var count := 0

	func _init() -> void:
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_uv(Vector2.ZERO)

	func set_xf(origin: Vector3, rot_y: float = 0.0) -> void:
		xf = Transform3D(Basis(Vector3.UP, rot_y), origin)

	func set_basis(basis: Basis, origin: Vector3) -> void:
		xf = Transform3D(basis, origin)

	func reset_xf() -> void:
		xf = Transform3D.IDENTITY

	func _v(p: Vector3) -> Vector3:
		return xf * p

	func _n(n: Vector3) -> Vector3:
		var out := xf.basis * n
		return out.normalized() if out.length_squared() > 0.000001 else Vector3.UP

	func tri(a: Vector3, b: Vector3, c: Vector3, color: Color, normal: Vector3 = Vector3.ZERO) -> void:
		var n := normal
		if n == Vector3.ZERO:
			n = (b - a).cross(c - a).normalized()
		var nn := _n(n)
		st.set_normal(nn)
		st.set_color(color)
		st.add_vertex(_v(a))
		st.set_normal(nn)
		st.set_color(color)
		st.add_vertex(_v(b))
		st.set_normal(nn)
		st.set_color(color)
		st.add_vertex(_v(c))
		count += 1

	func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color, normal: Vector3 = Vector3.ZERO) -> void:
		var n := normal
		if n == Vector3.ZERO:
			n = (b - a).cross(c - a).normalized()
		tri(a, b, c, color, n)
		tri(a, c, d, color, n)

	## Axis-aligned box centred at `center`, optionally rotated around Y. `top_color` overrides the top face.
	func box(center: Vector3, size: Vector3, color: Color, rot_y: float = 0.0, top_color: Color = Color(-1, -1, -1)) -> void:
		var hx := size.x * 0.5
		var hy := size.y * 0.5
		var hz := size.z * 0.5
		var b := Basis(Vector3.UP, rot_y)
		var tc := color if top_color.r < 0.0 else top_color
		var bd := MeshKit.shade(color, -0.12)
		# local faces
		_face_box(Vector3(-hx, hy, -hz), Vector3(hx, hy, -hz), Vector3(hx, hy, hz), Vector3(-hx, hy, hz), tc, Vector3.UP, center, b)        # top
		_face_box(Vector3(-hx, -hy, hz), Vector3(hx, -hy, hz), Vector3(hx, -hy, -hz), Vector3(-hx, -hy, -hz), bd, Vector3.DOWN, center, b)  # bottom
		_face_box(Vector3(hx, -hy, -hz), Vector3(hx, hy, -hz), Vector3(hx, hy, hz), Vector3(hx, -hy, hz), color, Vector3.RIGHT, center, b)  # +X
		_face_box(Vector3(-hx, -hy, hz), Vector3(-hx, hy, hz), Vector3(-hx, hy, -hz), Vector3(-hx, -hy, -hz), color, Vector3.LEFT, center, b) # -X
		_face_box(Vector3(-hx, -hy, hz), Vector3(hx, -hy, hz), Vector3(hx, hy, hz), Vector3(-hx, hy, hz), color, Vector3.BACK, center, b)    # +Z
		_face_box(Vector3(hx, -hy, -hz), Vector3(-hx, -hy, -hz), Vector3(-hx, hy, -hz), Vector3(hx, hy, -hz), color, Vector3.FORWARD, center, b) # -Z

	func _face_box(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color, n: Vector3, center: Vector3, basis: Basis) -> void:
		var ta := center + basis * a
		var tb := center + basis * b
		var tc := center + basis * c
		var td := center + basis * d
		var nn := _n(basis * n)
		# emit directly (avoid double transform)
		for p in [ta, tb, tc, ta, tc, td]:
			st.set_normal(nn)
			st.set_color(color)
			st.add_vertex(xf * p)
		count += 2

	## Flat horizontal rectangle patch (top-facing) centred at `center`.
	func plane(center: Vector3, size: Vector2, color: Color, rot_y: float = 0.0) -> void:
		var hx := size.x * 0.5
		var hz := size.y * 0.5
		var b := Basis(Vector3.UP, rot_y)
		var a := center + b * Vector3(-hx, 0, -hz)
		var bb := center + b * Vector3(hx, 0, -hz)
		var c := center + b * Vector3(hx, 0, hz)
		var d := center + b * Vector3(-hx, 0, hz)
		quad(a, bb, c, d, color, Vector3.UP)

	## Gable roof: ridge along local X. `center` is the base centre; `size.x` = length, `size.z` = width, `size.y` = height.
	func gable(center: Vector3, size: Vector3, color: Color, rot_y: float = 0.0, end_color: Color = Color(-1, -1, -1), thickness: float = 0.0) -> void:
		var hl := size.x * 0.5
		var hw := size.z * 0.5
		var h := size.y
		var b := Basis(Vector3.UP, rot_y)
		var rl := center + b * Vector3(-hl, h, 0)
		var rr := center + b * Vector3(hl, h, 0)
		var bl := center + b * Vector3(-hl, 0, -hw)
		var br := center + b * Vector3(hl, 0, -hw)
		var fl := center + b * Vector3(-hl, 0, hw)
		var fr := center + b * Vector3(hl, 0, hw)
		var n_front := (b * Vector3(0, hw, h)).normalized()   # faces -Z
		var n_back := (b * Vector3(0, hw, -h)).normalized()   # faces +Z
		var c_light := MeshKit.shade(color, 0.08)
		var c_dark := MeshKit.shade(color, -0.06)
		quad(rl, rr, br, bl, c_light, n_front)
		quad(rr, rl, fl, fr, c_dark, n_back)
		var ec := color if end_color.r < 0.0 else end_color
		tri(bl, rl, fl, ec, (b * Vector3.LEFT).normalized())
		tri(br, fr, rr, ec, (b * Vector3.RIGHT).normalized())
		if thickness > 0.0:
			# thin eave underside + ridge cap
			quad(bl, fl, fr, br, MeshKit.shade(color, -0.35), (b * Vector3.DOWN).normalized())
			quad(rl + Vector3(0, 0.02, 0), rr + Vector3(0, 0.02, 0), rr + Vector3(0, 0.02, 0), rl + Vector3(0, 0.02, 0), color, Vector3.UP)

	## Cylinder / cone along local Y with base at `base`. radius_top >= 0 turns it into a frustum.
	func cyl(base: Vector3, radius_bottom: float, radius_top: float, height: float, sides: int, color: Color, rot_y: float = 0.0, cap: bool = true, top_color: Color = Color(-1, -1, -1)) -> void:
		var b := Basis(Vector3.UP, rot_y)
		var rb := radius_bottom
		var rt := radius_top if radius_top >= 0.0 else radius_bottom
		var tc := color if top_color.r < 0.0 else top_color
		var slope := (rb - rt) / maxf(height, 0.001)
		for i in sides:
			var a0 := float(i) * TAU / float(sides)
			var a1 := float(i + 1) * TAU / float(sides)
			var d0 := Vector3(cos(a0), 0, sin(a0))
			var d1 := Vector3(cos(a1), 0, sin(a1))
			var p0 := base + b * (d0 * rb)
			var p1 := base + b * (d1 * rb)
			var p2 := base + b * (d1 * rt + Vector3(0, height, 0))
			var p3 := base + b * (d0 * rt + Vector3(0, height, 0))
			var n := (b * (d0 + d1).normalized() + Vector3(0, slope, 0)).normalized()
			var c := MeshKit.shade(color, -0.05 if i % 2 == 0 else 0.04)
			if rt <= 0.001:
				tri(p0, p1, base + b * Vector3(0, height, 0), c, n)
			else:
				quad(p0, p1, p2, p3, c, n)
			if cap and rt > 0.001:
				tri(base + b * Vector3(0, height, 0), p3, p2, tc, (b * Vector3.UP).normalized())

	## Low-poly sphere / ellipsoid.
	func sphere(center: Vector3, radius: float, segs: int, rings: int, color: Color, squash: Vector3 = Vector3.ONE, rot_y: float = 0.0) -> void:
		var b := Basis(Vector3.UP, rot_y)
		for r in rings:
			var v0 := PI * float(r) / float(rings) - PI * 0.5
			var v1 := PI * float(r + 1) / float(rings) - PI * 0.5
			for s in segs:
				var u0 := TAU * float(s) / float(segs)
				var u1 := TAU * float(s + 1) / float(segs)
				var p00 := Vector3(cos(v0) * cos(u0), sin(v0), cos(v0) * sin(u0))
				var p01 := Vector3(cos(v0) * cos(u1), sin(v0), cos(v0) * sin(u1))
				var p10 := Vector3(cos(v1) * cos(u0), sin(v1), cos(v1) * sin(u0))
				var p11 := Vector3(cos(v1) * cos(u1), sin(v1), cos(v1) * sin(u1))
				var q00 := center + b * (p00 * squash * radius)
				var q01 := center + b * (p01 * squash * radius)
				var q10 := center + b * (p10 * squash * radius)
				var q11 := center + b * (p11 * squash * radius)
				var n := (b * ((p00 + p11) * 0.5)).normalized()
				var c := MeshKit.shade(color, -0.06 if (r + s) % 2 == 0 else 0.05)
				if r == 0:
					tri(q00, q10, q11, c, n)
				elif r == rings - 1:
					tri(q00, q10, q01, c, n)
				else:
					quad(q00, q10, q11, q01, c, n)

	## Tube between two points with square-ish cross-section (for wires, pipes, bike frames).
	func beam(a: Vector3, b: Vector3, thickness: float, color: Color, thickness_z: float = -1.0) -> void:
		var dir := b - a
		var length := dir.length()
		if length < 0.0001:
			return
		var tz := thickness if thickness_z < 0.0 else thickness_z
		# build an orthonormal frame
		var fwd := dir / length
		var up := Vector3.UP if absf(fwd.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT
		var side := fwd.cross(up).normalized()
		var ortho_up := side.cross(fwd).normalized()
		var hx := thickness * 0.5
		var hz := tz * 0.5
		var c0 := a + side * hx + ortho_up * hz
		var c1 := a - side * hx + ortho_up * hz
		var c2 := a - side * hx - ortho_up * hz
		var c3 := a + side * hx - ortho_up * hz
		var d0 := c0 + dir
		var d1 := c1 + dir
		var d2 := c2 + dir
		var d3 := c3 + dir
		var cc := MeshKit.shade(color, -0.08)
		quad(c0, c1, d1, d0, color, ortho_up)
		quad(c2, c3, d3, d2, cc, -ortho_up)
		quad(c3, c0, d0, d3, MeshKit.shade(color, -0.03), side)
		quad(c1, c2, d2, d1, cc, -side)

	## Flat ribbon strip on the ground following a polyline (for roads and paths).
	func ribbon(points: Array, width: float, color: Color, y: float = 0.02, color_alt: Color = Color(-1, -1, -1)) -> void:
		for i in range(points.size() - 1):
			var p0: Vector3 = points[i]
			var p1: Vector3 = points[i + 1]
			var d := Vector3(p1.x - p0.x, 0, p1.z - p0.z)
			if d.length() < 0.001:
				continue
			var side := Vector3(-d.z, 0, d.x).normalized() * (width * 0.5)
			var a := Vector3(p0.x, y, p0.z) - side
			var b := Vector3(p0.x, y, p0.z) + side
			var c := Vector3(p1.x, y, p1.z) + side
			var e := Vector3(p1.x, y, p1.z) - side
			for pair in [[a,0.0],[b,1.0],[c,1.0],[a,0.0],[c,1.0],[e,0.0]]:
				st.set_normal(Vector3.UP)
				st.set_color(color)
				st.set_uv(Vector2(pair[1],0.0))
				st.add_vertex(pair[0])
			count += 2

	func commit(parent: Node, mesh_name: String = "Mesh", material: Material = null, cast_shadow: bool = true) -> MeshInstance3D:
		var mi := MeshInstance3D.new()
		mi.name = mesh_name
		if count == 0:
			parent.add_child(mi)
			return mi
		var mesh := st.commit()
		mi.mesh = mesh
		if material != null:
			mi.material_override = material
		else:
			mi.material_override = MeshKit.vc_material()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(mi)
		return mi
