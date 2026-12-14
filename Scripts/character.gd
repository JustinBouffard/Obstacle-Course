extends CharacterBody3D

const SWIM_SPEED := 5.0
const SWIM_VERTICAL_SPEED := 4.0
const SWIM_BUOYANCY_SPEED := 1.5
const SWIM_FLOAT_DEPTH := 3.4
const SWIM_PIVOT := Vector3(0.0, 1.8, 0.0)
const SWIM_IDLE_PITCH := 1.4
const SWIM_MIN_PITCH := 1.1
const SWIM_MAX_PITCH := 2.1

@export var camera: Camera3D
@export var player_model: Node3D

@export var SPEED = 5.0
@export var RUN_SPEED = 15.0
@export var JUMP_VELOCITY = 4.5
@export var max_jumps := 2
@export var rotation_speed := 10.0
@export var spawn_point : Node3D

var jump_count = max_jumps
var current_speed = SPEED
var is_running: bool

var min_fov = 25
var max_fov = 150

var did_double_jump := false
var input_enabled := true
var triggered := false
var swim_area: Area3D
var swim_yaw := 0.0
var swim_pitch := 0.0

@onready var animation_player: AnimationPlayer = $AnimationPlayer
@onready var animation_tree: AnimationTree = $AnimationTree
@onready var model_scale: Vector3 = player_model.scale
@onready var model_origin: Vector3 = player_model.position

func _ready() -> void:
	var swim_animation: Animation = animation_player.get_animation("StrutWalking").duplicate()
	for track in swim_animation.get_track_count():
		var path := swim_animation.track_get_path(track)
		if path.get_subname_count() == 0:
			continue
		var bone := path.get_subname(0)
		if bone != "mixamorigLeftArm" and bone != "mixamorigRightArm":
			continue
		var side := 1.0 if bone == "mixamorigLeftArm" else -1.0
		var phase := 0.0 if side > 0.0 else PI
		for key in swim_animation.track_get_key_count(track):
			var time := swim_animation.track_get_key_time(track, key)
			var stroke := sin(time / swim_animation.length * TAU + phase) * 1.1
			var original: Quaternion = swim_animation.track_get_key_value(track, key)
			swim_animation.track_set_key_value(track, key, Quaternion(Vector3.UP * side, stroke) * original)
	var library := AnimationLibrary.new()
	library.add_animation("Swim", swim_animation)
	animation_player.add_animation_library("swimming", library)

func _physics_process(delta: float) -> void:
	if input_enabled:
		# Remember whether we were on the floor before movement.
		var was_on_floor = is_on_floor()
		var swimming := is_instance_valid(swim_area)

		# Gravity
		if swimming:
			# Camera-relative horizontal swimming; the camera's pitch is ignored.
			var swim_input := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
			var swim_vertical := Input.get_axis("swim_down", "ui_accept")
			var swim_forward := -camera.global_transform.basis.z
			var swim_right := camera.global_transform.basis.x
			swim_forward.y = 0.0
			swim_right.y = 0.0
			var swim_velocity := (
				swim_right.normalized() * swim_input.x
				+ swim_forward.normalized() * -swim_input.y
			)
			if swim_input != Vector2.ZERO:
				swim_velocity = swim_velocity.normalized() * SWIM_SPEED
			if swim_vertical != 0.0:
				swim_velocity.y += swim_vertical * SWIM_VERTICAL_SPEED
			else:
				swim_velocity.y = SWIM_BUOYANCY_SPEED
			velocity = swim_velocity
			if swim_vertical >= 0.0:
				# Floating keeps the body under the surface; only a deliberate rise climbs out.
				var depth_limit: float = swim_area.get_climb_height(global_position) if swim_vertical > 0.0 else swim_area.get_surface_height() - SWIM_FLOAT_DEPTH
				var distance_to_cap: float = depth_limit - global_position.y
				velocity.y = maxf(-SWIM_BUOYANCY_SPEED, minf(velocity.y, distance_to_cap / delta))
		elif not is_on_floor():
			velocity += get_gravity() * delta
		else:
			jump_count = max_jumps

		# Jump
		if not swimming and Input.is_action_just_pressed("ui_accept") and jump_count > 0:
			velocity.y = JUMP_VELOCITY

			# If one jump was remaining, this is the double jump.
			if jump_count == 1:
				did_double_jump = true
			else:
				did_double_jump = false

			jump_count -= 1

		# Running
		if swimming:
			current_speed = SWIM_SPEED
			is_running = false
		elif Input.is_action_pressed("run"):
			current_speed = RUN_SPEED
			is_running = true
		else:
			current_speed = SPEED
			is_running = false

		# Get movement input
		var input_dir := Input.get_vector(
			"ui_left",
			"ui_right",
			"ui_up",
			"ui_down"
		)

		# Camera-relative movement
		var camera_forward := -camera.global_transform.basis.z
		var camera_right := camera.global_transform.basis.x

		# Ignore camera's vertical angle.
		camera_forward.y = 0
		camera_right.y = 0

		camera_forward = camera_forward.normalized()
		camera_right = camera_right.normalized()

		var direction := (
			camera_right * input_dir.x +
			camera_forward * -input_dir.y
		).normalized()

		# Movement + character rotation
		if swimming:
			pass
		elif direction:
			velocity.x = direction.x * current_speed
			velocity.z = direction.z * current_speed

			if not swimming:
				# Rotate the MODEL toward the movement direction.
				var target_rotation := atan2(
					direction.x,
					direction.z
				)

				player_model.rotation.y = lerp_angle(
					player_model.rotation.y,
					target_rotation,
					rotation_speed * delta
				)
		else:
			velocity.x = move_toward(
				velocity.x,
				0,
				current_speed
			)

			velocity.z = move_toward(
				velocity.z,
				0,
				current_speed
			)

		# Move first so is_on_floor() gets updated.
		move_and_slide()

		# Update animations after movement.
		if swimming:
			orient_swimmer(delta)
		else:
			animate(was_on_floor)

		if not triggered:
			for i in get_slide_collision_count():
				var collision := get_slide_collision(i)
				var collider = collision.get_collider()
				# Only the top of the platform counts, not its sides.
				if collision.get_normal().y > 0.7 and collider.is_in_group("end_zone"):
					_on_end_zone_touched(collider as EndZone)
					break


func _unhandled_input(event):
	if event is InputEventMouseButton:
		match event.button_index:
			MOUSE_BUTTON_WHEEL_UP:
				camera.fov = clamp(
					camera.fov + 1,
					min_fov,
					max_fov
				)

			MOUSE_BUTTON_WHEEL_DOWN:
				camera.fov = clamp(
					camera.fov - 1,
					min_fov,
					max_fov
				)

func respawn():
	leave_swimming()
	global_position = spawn_point.global_position
	velocity = Vector3.ZERO
	jump_count = max_jumps

func set_checkpoint(checkpoint: Node3D) -> void:
	spawn_point = checkpoint

func enter_water(area: Area3D) -> void:
	swim_area = area
	velocity.y = 0.0
	jump_count = max_jumps
	swim_yaw = player_model.rotation.y
	swim_pitch = SWIM_IDLE_PITCH
	animation_tree.active = false
	animation_player.play("swimming/Swim")

func orient_swimmer(delta: float) -> void:
	var horizontal_speed := Vector2(velocity.x, velocity.z).length()
	var weight := clampf(rotation_speed * delta, 0.0, 1.0)
	if horizontal_speed > 0.05:
		swim_yaw = lerp_angle(swim_yaw, atan2(velocity.x, velocity.z), weight)
	# Pitch is measured from upright; keep the body tilted so it is never standing.
	var target_pitch := SWIM_IDLE_PITCH
	if velocity.length() > 0.5:
		target_pitch = clampf(atan2(horizontal_speed, velocity.y), SWIM_MIN_PITCH, SWIM_MAX_PITCH)
	swim_pitch = lerpf(swim_pitch, target_pitch, weight)
	var rotation_basis := Basis.from_euler(Vector3(swim_pitch, swim_yaw, 0.0))
	player_model.basis = rotation_basis.scaled_local(model_scale)
	# Rotate around the body's center instead of the feet.
	player_model.position = model_origin + SWIM_PIVOT - rotation_basis * SWIM_PIVOT

func exit_water(area: Area3D) -> void:
	if swim_area == area:
		leave_swimming()

func leave_swimming() -> void:
	if is_instance_valid(swim_area):
		swim_area = null
		player_model.basis = Basis.from_euler(Vector3(0.0, swim_yaw, 0.0)).scaled_local(model_scale)
		player_model.position = model_origin
		if not triggered:
			animation_tree.active = true

func animate(was_on_floor: bool):
	var horizontal_speed = Vector2(
		velocity.x,
		velocity.z
	).length()

	# Idle
	$AnimationTree["parameters/conditions/is_idle"] = (
		is_on_floor()
		and horizontal_speed < 0.05
	)

	# Walking
	$AnimationTree["parameters/conditions/is_walking"] = (
		is_on_floor()
		and horizontal_speed >= 0.05
		and not is_running
	)

	# Running
	$AnimationTree["parameters/conditions/is_running"] = (
		is_on_floor()
		and is_running
		and horizontal_speed > 0.05
	)

	# First jump
	$AnimationTree["parameters/conditions/is_jumping"] = (
		was_on_floor
		and not is_on_floor()
		and velocity.y > 0
	)

	# Double jump
	$AnimationTree["parameters/conditions/is_double_jumping"] = (
		did_double_jump
	)

	# Falling
	$AnimationTree["parameters/conditions/is_falling"] = (
		not is_on_floor()
		and velocity.y < 0
	)

	# Landing
	$AnimationTree["parameters/conditions/is_landing"] = (
		not was_on_floor
		and is_on_floor()
	)

	# Jump button
	$AnimationTree["parameters/conditions/jump_pressed"] = (
		Input.is_action_just_pressed("ui_accept")
	)

	did_double_jump = false

func play_salsa():
	animation_player.play("SalsaDancing")

func set_input_enabled(value: bool):
	input_enabled = value

func _on_end_zone_touched(end_zone: EndZone):
	triggered = true
	input_enabled = false
	velocity = Vector3.ZERO
	animation_tree.active = false
	leave_swimming()
	player_model.basis = Basis.from_euler(Vector3(0.0, swim_yaw, 0.0)).scaled_local(model_scale)
	player_model.position = model_origin

	end_zone.congrats_label.text = "Congradulations!"
	end_zone.congrats_label.show()
	play_salsa()
