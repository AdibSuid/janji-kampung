extends RefCounted
## Leave CanvasItems at native resolution. Bound 3D cost on dense phone screens.
static func apply(view: Viewport, world: Node3D, saver: bool) -> void:
	if Engine.max_fps != 0:
		Engine.max_fps = 30 if saver else 60
	var phone := OS.has_feature("mobile") or OS.has_feature("android")
	var height := float(view.get_window().size.y)
	var scale := .82 if saver else 1.
	if phone and height>0.:
		scale = minf(scale,(720. if saver else 1080.)/height)
	view.scaling_3d_scale = clampf(scale,.4,1.)
	view.msaa_3d = Viewport.MSAA_DISABLED if saver or phone else Viewport.MSAA_2X
	view.mesh_lod_threshold = 2.4 if saver else 1.35
	world.sun.directional_shadow_max_distance = 24. if saver else 42.
	world.sun.directional_shadow_blend_splits = not saver
	if world.economy == saver: return
	world.economy = saver
	world.last_env_key = ""
	for node in world.world_root.get_children():
		if node is MultiMeshInstance3D:
			if node.name.begins_with("rumput"):
				node.visibility_range_end = 31. if saver else 48.
			elif node.name.begins_with("Rice_"):
				node.visibility_range_end = 68. if saver else 97.
			else:
				node.visibility_range_end = 87. if saver else 119.
