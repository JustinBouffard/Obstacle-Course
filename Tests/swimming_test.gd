extends SceneTree

const LEVEL_SCENE = preload("res://Scenes/obstacle_course.tscn")

var failures := 0
var player: CharacterBody3D


func _initialize() -> void:
	call_deferred("run_tests")


func run_tests() -> void:
	var level := LEVEL_SCENE.instantiate()
	root.add_child(level)
	current_scene = level
	player = level.get_node("FighterCharacter")
	var section: Node3D = level.get_node("Env/SwimmingSection")
	var checkpoint: Node3D = section.get_node("CheckpointSpawn")
	var dive_key := InputEventKey.new()
	dive_key.physical_keycode = KEY_CTRL
	check(InputMap.action_has_event("swim_down", dive_key), "Ctrl is bound to dive")
	player.global_position = checkpoint.global_position
	await wait_frames(5)
	check(player.spawn_point == checkpoint, "entry activates the checkpoint")

	await move_until("ui_left", "x", -230.0, false)
	check(is_instance_valid(player.swim_area), "walking off the deck enters water")
	var skeleton: Skeleton3D = player.get_node("Node/Skeleton3D")
	var left_arm := skeleton.find_bone("mixamorigLeftArm")
	var arm_pose := skeleton.get_bone_pose_rotation(left_arm)
	var animation_position: float = player.animation_player.current_animation_position
	await wait_frames(20)
	check(player.animation_player.is_playing(), "swimming animation plays")
	check(player.animation_player.current_animation == "swimming/Swim", "swimming uses the stroke animation")
	check(absf(player.animation_player.current_animation_position - animation_position) > 0.1, "swimming animation advances")
	check(not skeleton.get_bone_pose_rotation(left_arm).is_equal_approx(arm_pose), "swimming animation moves the arms")

	Input.action_press("ui_left")
	await wait_frames(30)
	check(absf(player.player_model.global_basis.y.normalized().dot(Vector3.UP)) < 0.9, "swimmer is not upright while moving")
	check(player.player_model.global_basis.y.normalized().dot(Vector3(player.velocity.x, 0, player.velocity.z).normalized()) > 0.4, "swimmer's head leads horizontal travel")
	check(player.player_model.global_position.distance_to(player.global_position) < 3.0, "model stays near the capsule")

	Input.action_release("ui_left")
	Input.action_press("swim_down")
	await wait_frames(35)
	check(player.player_model.global_basis.y.normalized().y < -0.2, "swimmer tilts downward when diving")
	check(absf(player.player_model.global_basis.y.normalized().dot(Vector3.UP)) < 0.9, "swimmer is not upright while diving")
	Input.action_release("swim_down")
	Input.action_press("ui_accept")
	await wait_frames(30)
	check(player.player_model.global_basis.y.normalized().y > 0.2, "swimmer tilts upward when rising")
	check(absf(player.player_model.global_basis.y.normalized().dot(Vector3.UP)) < 0.9, "swimmer is not upright while rising")
	Input.action_release("ui_accept")
	await wait_frames(30)
	check(absf(player.player_model.global_basis.y.normalized().dot(Vector3.UP)) < 0.9, "swimmer is not upright when idle")

	var initial_height := player.global_position.y
	Input.action_press("swim_down")
	await wait_frames(50)
	Input.action_release("swim_down")
	check(player.global_position.y < initial_height - 2.0, "dive input moves down")
	var float_height := player.global_position.y
	await wait_frames(20)
	check(player.global_position.y > float_height + 0.3, "releasing dive rises toward the surface")
	await wait_frames(180)
	check(absf(player.global_position.y - (section.global_position.y + 2.5 - 3.4)) < 0.1, "buoyancy keeps the body under the water surface")

	player.respawn()
	await wait_frames(5)
	check(not is_instance_valid(player.swim_area), "respawning clears swimming state")
	check(player.animation_tree.active and is_zero_approx(player.player_model.rotation.x), "respawning restores land animation and posture")
	check(player.global_position.distance_to(checkpoint.global_position) < 1.0, "respawn returns to checkpoint")
	await move_until("ui_left", "x", -230.0, false)
	check(is_instance_valid(player.swim_area), "water can be entered again after respawn")
	Input.action_press("ui_accept")
	await wait_frames(60)
	Input.action_press("ui_right")
	await wait_frames(90)
	Input.action_release("ui_right")
	Input.action_release("ui_accept")
	check(not is_instance_valid(player.swim_area) and player.global_position.y > 2.2, "swimmer can climb back onto the entry deck")
	await move_until("ui_left", "x", -230.0, false)
	Input.action_press("ui_left")
	await wait_frames(150)
	Input.action_release("ui_left")
	check(player.global_position.x > -237.0, "first baffle blocks the direct path")
	var hazard: Area3D = section.get_node("MovingHazard1")
	player.global_position = hazard.global_position
	await wait_frames(10)
	check(player.global_position.distance_to(checkpoint.global_position) < 1.0, "moving hazard returns player to checkpoint")
	check(not is_instance_valid(player.swim_area), "hazard respawn clears swimming state")
	await move_until("ui_left", "x", -230.0, false)
	Input.action_press("swim_down")
	await wait_frames(120)
	check(player.global_position.y < -4.5, "player can dive beneath the moving hazards")

	await move_until("ui_down", "z", -236.35, true)
	await move_until("ui_left", "x", -241.0, false)
	await move_until("ui_up", "z", -247.35, false)
	await move_until("ui_left", "x", -255.0, false)
	Input.action_release("swim_down")
	Input.action_press("ui_accept")
	await wait_frames(120)
	Input.action_release("ui_accept")
	check(player.global_position.y < 1.0, "mid-pool rise stays below the edge climb height")
	Input.action_press("swim_down")
	await move_until("ui_down", "z", -236.35, true)
	await move_until("ui_left", "x", -269.0, false)
	await move_until("ui_up", "z", -247.35, false)
	await move_until("ui_left", "x", -283.0, false)

	Input.action_release("swim_down")
	Input.action_press("ui_left")
	await wait_frames(300)
	Input.action_release("ui_left")
	check(not player.triggered, "touching the side of the end platform does not win")
	Input.action_press("ui_accept")
	await wait_frames(120)
	Input.action_press("ui_left")
	await wait_frames(180)
	Input.action_release("ui_left")
	Input.action_release("ui_accept")
	check(player.triggered, "exit platform completes the course")
	check(not is_instance_valid(player.swim_area), "swimming ends on the exit platform")
	check(player.player_model.global_basis.y.normalized().dot(Vector3.UP) > 0.99, "character is upright for the dance")

	level.queue_free()
	await process_frame
	if failures == 0:
		print("Swimming tests passed")
	quit(1 if failures else 0)


func wait_frames(count: int) -> void:
	for i in count:
		await physics_frame


func move_until(action: String, axis: String, target: float, increasing: bool) -> void:
	Input.action_press(action)
	for i in 300:
		await physics_frame
		var value: float = player.global_position[axis]
		if (increasing and value >= target) or (not increasing and value <= target):
			break
	Input.action_release(action)
	var value: float = player.global_position[axis]
	check((increasing and value >= target) or (not increasing and value <= target), "route reaches " + action + " " + str(target))


func check(condition: bool, description: String) -> void:
	if not condition:
		failures += 1
		push_error("Failed: " + description)



