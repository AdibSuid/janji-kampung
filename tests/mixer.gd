extends RefCounted
## A fixed-FPS headless run can quit before the threaded mixer releases its
## last buffers. Release the scene, then drain real audio callbacks.
static func drain(scene: Node) -> void:
	var tree := scene.get_tree()
	scene.queue_free()
	await tree.process_frame
	var deadline := Time.get_ticks_msec()+190
	while Time.get_ticks_msec()<deadline:
		OS.delay_msec(8)
		await tree.process_frame
