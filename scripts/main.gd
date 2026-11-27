extends Node2D

const FIELD := Rect2(40.0, 40.0, 880.0, 460.0)
const PLAYER_SPEED := 250.0
const SUPPORT_SPEED := 170.0
const DEFENDER_SPEED := 150.0
const OPPONENT_CARRY_SPEED := 115.0
const OPPONENT_SHOT_RANGE := 300.0
const OPPONENT_SHOT_DELAY := 0.6
const SHOT_LANE_CLEARANCE := 32.0
const MAX_PASS_CHARGE := 1.0
const KICK_PICKUP_GRACE := 0.12
const KICKER_REACQUIRE_DELAY := 0.8
const TACKLE_RANGE := 72.0
const TACKLE_RECOVERY := 0.8
const BALL_FRICTION := 260.0
const GOAL_TOP := 220.0
const GOAL_BOTTOM := 320.0

var player_position := Vector2(260.0, 270.0)
var teammate_position := Vector2(370.0, 350.0)
var defender_position := Vector2(700.0, 270.0)
var ball_position := Vector2(288.0, 270.0)
var ball_velocity := Vector2.ZERO
var ball_height := 0.0
var ball_vertical_velocity := 0.0
var ball_owner := 0
var selected_player := 0
var blue_score := 0
var red_score := 0
var defender_possession_time := 0.0
var defender_recovery_time := 0.0
var ball_pickup_grace_time := 0.0
var ball_kicker := -1
var kicker_reacquire_time := 0.0
var charged_action := ""
var pass_charge_time := 0.0
var pass_charge_started_msec := 0


func _input(event: InputEvent) -> void:
	for action in ["pass", "lob_pass", "through_ball"]:
		if event.is_action_pressed(action, false):
			if (ball_owner == 0 or ball_owner == 1) and charged_action == "":
				_begin_pass_charge(action)
			return
		elif event.is_action_released(action):
			if charged_action == action:
				_release_pass_charge()
			return


func _physics_process(delta: float) -> void:
	defender_recovery_time = maxf(0.0, defender_recovery_time - delta)
	ball_pickup_grace_time = maxf(0.0, ball_pickup_grace_time - delta)
	kicker_reacquire_time = maxf(0.0, kicker_reacquire_time - delta)
	if Input.is_action_just_pressed("switch_player"):
		selected_player = 1 - selected_player

	var movement := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if selected_player == 0:
		player_position = _clamp_to_field(player_position + movement * PLAYER_SPEED * delta)
	else:
		teammate_position = _clamp_to_field(teammate_position + movement * PLAYER_SPEED * delta)

	if selected_player == 0:
		teammate_position = teammate_position.move_toward(
			_clamp_to_field(player_position + Vector2(140.0, 110.0)), SUPPORT_SPEED * delta
		)
	else:
		player_position = player_position.move_toward(
			_clamp_to_field(teammate_position + Vector2(140.0, -110.0)), SUPPORT_SPEED * delta
		)

	_update_defender(delta)
	var tackled := _try_tackle()
	if ball_owner == 0:
		ball_position = player_position + Vector2(24.0, 0.0)
	elif ball_owner == 1:
		ball_position = teammate_position + Vector2(24.0, 0.0)
	elif ball_owner == 2:
		ball_position = defender_position + Vector2(-24.0, 0.0)
	else:
		_update_ball(delta)

	if (ball_owner == 0 or ball_owner == 1) and not tackled:
		_update_kick_input()
	elif ball_owner != 0 and ball_owner != 1:
		_clear_pass_charge()

	queue_redraw()


func _clamp_to_field(position: Vector2) -> Vector2:
	return Vector2(
		clampf(position.x, FIELD.position.x + 18.0, FIELD.end.x - 18.0),
		clampf(position.y, FIELD.position.y + 18.0, FIELD.end.y - 18.0)
	)


func _update_defender(delta: float) -> void:
	if defender_recovery_time > 0.0:
		return

	if ball_owner == 2:
		_update_opponent_attack(delta)
		return

	var target := ball_position
	if ball_owner == 0:
		target = player_position
	elif ball_owner == 1:
		target = teammate_position
	defender_position = defender_position.move_toward(target, DEFENDER_SPEED * delta)

	if (
		ball_owner == -1
		and ball_pickup_grace_time <= 0.0
		and ball_height <= 12.0
		and defender_position.distance_to(ball_position) < 22.0
	):
		ball_owner = 2
		defender_possession_time = 0.0
	elif (ball_owner == 0 or ball_owner == 1) and defender_position.distance_to(target) < 30.0:
		ball_owner = 2
		defender_possession_time = 0.0


func _update_opponent_attack(delta: float) -> void:
	defender_possession_time += delta
	var target := _best_goal_target()
	var lane_clearance := _shot_lane_clearance(target)
	var goal_distance := defender_position.distance_to(target)

	if (
		defender_possession_time >= OPPONENT_SHOT_DELAY
		and goal_distance <= OPPONENT_SHOT_RANGE
		and lane_clearance >= SHOT_LANE_CLEARANCE
	):
		_defender_shoot(target)
		return

	var direction := (target - defender_position).normalized()
	var nearest_blue_position := player_position
	var nearest_blue_distance := defender_position.distance_to(player_position)
	var teammate_distance := defender_position.distance_to(teammate_position)
	if teammate_distance < nearest_blue_distance:
		nearest_blue_position = teammate_position
		nearest_blue_distance = teammate_distance

	if nearest_blue_distance < 150.0:
		var space_direction := (defender_position - nearest_blue_position).normalized()
		var avoidance := (150.0 - nearest_blue_distance) / 150.0
		direction = (direction + space_direction * avoidance * 1.5).normalized()

	defender_position = _clamp_to_field(
		defender_position + direction * OPPONENT_CARRY_SPEED * delta
	)


func _best_goal_target() -> Vector2:
	var best_target := Vector2(FIELD.position.x, 270.0)
	var best_clearance := -1.0
	for goal_y in [GOAL_TOP + 12.0, 270.0, GOAL_BOTTOM - 12.0]:
		var target := Vector2(FIELD.position.x, goal_y)
		var clearance := _shot_lane_clearance(target)
		if clearance > best_clearance:
			best_target = target
			best_clearance = clearance
	return best_target


func _shot_lane_clearance(target: Vector2) -> float:
	var shot_vector := target - defender_position
	var shot_length_squared := shot_vector.length_squared()
	if shot_length_squared == 0.0:
		return INF

	var nearest_distance := INF
	for blue_position in [player_position, teammate_position]:
		var projection := clampf(
			(blue_position - defender_position).dot(shot_vector) / shot_length_squared,
			0.0,
			1.0
		)
		var nearest_point := defender_position + shot_vector * projection
		nearest_distance = minf(nearest_distance, blue_position.distance_to(nearest_point))
	return nearest_distance


func _try_tackle() -> bool:
	var tackle_pressed := Input.is_action_pressed("shoot") or Input.is_action_pressed("tackle")
	if not tackle_pressed or ball_owner != 2:
		return false

	var controlled_position := player_position if selected_player == 0 else teammate_position
	if controlled_position.distance_to(defender_position) > TACKLE_RANGE:
		return false

	ball_owner = selected_player
	ball_position = controlled_position + Vector2(24.0, 0.0)
	ball_velocity = Vector2.ZERO
	ball_height = 0.0
	ball_vertical_velocity = 0.0
	ball_kicker = -1
	kicker_reacquire_time = 0.0
	defender_possession_time = 0.0
	defender_recovery_time = TACKLE_RECOVERY
	return true


func _defender_shoot(target: Vector2) -> void:
	ball_owner = -1
	ball_kicker = -1
	kicker_reacquire_time = 0.0
	ball_position = defender_position + Vector2(-24.0, 0.0)
	ball_velocity = (target - ball_position).normalized() * 520.0
	ball_vertical_velocity = 0.0
	defender_possession_time = 0.0


func _update_kick_input() -> void:
	if charged_action == "":
		for action in ["pass", "lob_pass", "through_ball"]:
			if Input.is_action_just_pressed(action):
				_begin_pass_charge(action)
				break

	_update_pass_charge_time()
	if charged_action != "" and not Input.is_action_pressed(charged_action):
		_release_pass_charge()
		return

	if Input.is_action_just_pressed("shoot"):
		_kick("shoot")


func _begin_pass_charge(action: String) -> void:
	charged_action = action
	pass_charge_started_msec = Time.get_ticks_msec()
	pass_charge_time = 0.0


func _release_pass_charge() -> void:
	_update_pass_charge_time()
	var action := charged_action
	var power := pass_charge_time / MAX_PASS_CHARGE
	_clear_pass_charge()
	if ball_owner == 0 or ball_owner == 1:
		_kick(action, power)


func _update_pass_charge_time() -> void:
	if charged_action != "":
		var elapsed := float(Time.get_ticks_msec() - pass_charge_started_msec) / 1000.0
		pass_charge_time = minf(elapsed, MAX_PASS_CHARGE)


func _clear_pass_charge() -> void:
	charged_action = ""
	pass_charge_time = 0.0
	pass_charge_started_msec = 0


func _kick(kind: String, power: float = 1.0) -> void:
	var carrier_position := player_position if ball_owner == 0 else teammate_position
	var receiver_position := teammate_position if ball_owner == 0 else player_position
	var direction := Vector2.RIGHT
	var speed := 420.0
	ball_vertical_velocity = 0.0

	if kind == "pass":
		var pass_target := carrier_position.lerp(
			receiver_position, lerpf(0.35, 1.15, power)
		)
		direction = (pass_target - carrier_position).normalized()
		speed = _ground_pass_speed(carrier_position.distance_to(pass_target))
	elif kind == "lob_pass":
		var lob_target := carrier_position.lerp(
			receiver_position, lerpf(0.35, 1.15, power)
		)
		direction = (lob_target - carrier_position).normalized()
		ball_vertical_velocity = lerpf(100.0, 300.0, power)
		var flight_time := 2.0 * sqrt(2.0 * ball_vertical_velocity / 720.0)
		speed = (
			carrier_position.distance_to(lob_target)
			+ 0.5 * BALL_FRICTION * flight_time * flight_time
		) / flight_time
	elif kind == "through_ball":
		var target := receiver_position + Vector2(40.0 + 120.0 * power, 0.0)
		direction = (target - carrier_position).normalized()
		speed = _ground_pass_speed(carrier_position.distance_to(target))
	elif kind == "shoot":
		var aim := Input.get_vector("move_left", "move_right", "move_up", "move_down")
		direction = aim if aim.length_squared() > 0.01 else Vector2.RIGHT
		speed = 700.0

	ball_kicker = ball_owner if ball_owner == 0 or ball_owner == 1 else -1
	kicker_reacquire_time = KICKER_REACQUIRE_DELAY if ball_kicker != -1 else 0.0
	ball_owner = -1
	ball_position = carrier_position + direction * 30.0
	ball_velocity = direction * speed
	ball_pickup_grace_time = KICK_PICKUP_GRACE


func _ground_pass_speed(distance: float) -> float:
	return sqrt(2.0 * BALL_FRICTION * distance * 1.1)


func _update_ball(delta: float) -> void:
	ball_position += ball_velocity * delta
	ball_velocity = ball_velocity.move_toward(Vector2.ZERO, BALL_FRICTION * delta)

	if ball_height > 0.0 or ball_vertical_velocity > 0.0:
		ball_height += ball_vertical_velocity * delta
		ball_vertical_velocity -= 720.0 * delta
		if ball_height <= 0.0:
			ball_height = 0.0
			ball_vertical_velocity = 0.0

	if ball_position.y < FIELD.position.y + 8.0 or ball_position.y > FIELD.end.y - 8.0:
		ball_velocity.y *= -0.75
		ball_position.y = clampf(ball_position.y, FIELD.position.y + 8.0, FIELD.end.y - 8.0)

	if ball_position.x >= FIELD.end.x and GOAL_TOP <= ball_position.y and ball_position.y <= GOAL_BOTTOM:
		blue_score += 1
		_reset_play()
	elif ball_position.x <= FIELD.position.x and GOAL_TOP <= ball_position.y and ball_position.y <= GOAL_BOTTOM:
		red_score += 1
		_reset_play()
	elif ball_position.x < FIELD.position.x:
		ball_velocity.x *= -0.75
		ball_position.x = FIELD.position.x
	elif ball_position.x > FIELD.end.x:
		ball_velocity.x *= -0.75
		ball_position.x = FIELD.end.x

	if ball_height <= 12.0 and ball_pickup_grace_time <= 0.0:
		var player_distance := ball_position.distance_to(player_position)
		var teammate_distance := ball_position.distance_to(teammate_position)
		var defender_distance := ball_position.distance_to(defender_position)
		if defender_distance < 22.0 and defender_distance < minf(player_distance, teammate_distance):
			ball_owner = 2
			ball_velocity = Vector2.ZERO
			defender_possession_time = 0.0
		else:
			var can_pickup_player := not (ball_kicker == 0 and kicker_reacquire_time > 0.0)
			var can_pickup_teammate := not (ball_kicker == 1 and kicker_reacquire_time > 0.0)
			if can_pickup_player and player_distance < 26.0:
				selected_player = 0
				ball_owner = 0
			elif can_pickup_teammate and teammate_distance < 26.0:
				selected_player = 1
				ball_owner = 1
			if ball_owner == 0 or ball_owner == 1:
				ball_kicker = -1
				kicker_reacquire_time = 0.0
				ball_velocity = Vector2.ZERO


func _reset_play() -> void:
	player_position = Vector2(260.0, 270.0)
	teammate_position = Vector2(370.0, 350.0)
	defender_position = Vector2(700.0, 270.0)
	ball_position = player_position + Vector2(24.0, 0.0)
	ball_velocity = Vector2.ZERO
	ball_height = 0.0
	ball_vertical_velocity = 0.0
	ball_owner = 0
	selected_player = 0
	defender_possession_time = 0.0
	defender_recovery_time = 0.0
	ball_pickup_grace_time = 0.0
	ball_kicker = -1
	kicker_reacquire_time = 0.0


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, Vector2(960.0, 540.0)), Color(0.08, 0.27, 0.14))
	draw_rect(FIELD, Color(0.16, 0.52, 0.25))
	for stripe in range(8):
		if stripe % 2 == 0:
			draw_rect(Rect2(FIELD.position.x + stripe * 110.0, FIELD.position.y, 110.0, FIELD.size.y), Color(0.18, 0.56, 0.27))

	draw_rect(FIELD, Color.WHITE, false, 3.0)
	draw_line(Vector2(480.0, FIELD.position.y), Vector2(480.0, FIELD.end.y), Color.WHITE, 2.0)
	draw_arc(Vector2(480.0, 270.0), 65.0, 0.0, TAU, 64, Color.WHITE, 2.0)
	draw_rect(Rect2(40.0, 155.0, 115.0, 230.0), Color.WHITE, false, 2.0)
	draw_rect(Rect2(805.0, 155.0, 115.0, 230.0), Color.WHITE, false, 2.0)
	draw_rect(Rect2(20.0, GOAL_TOP, 20.0, GOAL_BOTTOM - GOAL_TOP), Color(0.85, 0.85, 0.85), false, 3.0)
	draw_rect(Rect2(920.0, GOAL_TOP, 20.0, GOAL_BOTTOM - GOAL_TOP), Color(0.85, 0.85, 0.85), false, 3.0)
	draw_circle(Vector2(480.0, 270.0), 4.0, Color.WHITE)

	draw_circle(teammate_position, 14.0, Color(0.17, 0.62, 1.0))
	draw_circle(teammate_position + Vector2(-4.0, -3.0), 4.0, Color(0.95, 0.95, 1.0))
	draw_circle(player_position, 14.0, Color(0.15, 0.42, 0.95))
	draw_circle(player_position + Vector2(-4.0, -3.0), 4.0, Color(0.95, 0.95, 1.0))
	var selected_position := player_position if selected_player == 0 else teammate_position
	draw_arc(selected_position, 20.0, 0.0, TAU, 32, Color(1.0, 0.9, 0.25), 2.0)
	if charged_action != "":
		var meter_position := Vector2(
			clampf(selected_position.x - 26.0, FIELD.position.x, FIELD.end.x - 54.0),
			clampf(selected_position.y - 46.0, FIELD.position.y, FIELD.end.y - 16.0)
		)
		draw_rect(Rect2(meter_position, Vector2(52.0, 8.0)), Color(0.08, 0.08, 0.08, 0.85))
		draw_rect(
			Rect2(meter_position + Vector2(1.0, 1.0), Vector2(50.0 * pass_charge_time / MAX_PASS_CHARGE, 6.0)),
			Color(1.0, 0.85, 0.2)
		)
	draw_circle(defender_position, 15.0, Color(0.86, 0.16, 0.16))
	draw_circle(defender_position + Vector2(-4.0, -3.0), 4.0, Color(1.0, 0.82, 0.82))
	var drawn_ball := ball_position - Vector2(0.0, ball_height)
	draw_circle(drawn_ball + Vector2(2.0, 3.0), 7.0, Color(0.0, 0.0, 0.0, 0.25))
	draw_circle(drawn_ball, 6.0, Color.WHITE)
	draw_circle(drawn_ball, 2.0, Color(0.12, 0.12, 0.12))

	draw_string(ThemeDB.fallback_font, Vector2(28.0, 30.0), "BLUE  %d  -  %d  RED" % [blue_score, red_score], HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color.WHITE)
	draw_string(ThemeDB.fallback_font, Vector2(52.0, 525.0), "Move: Stick   A/B/Y: Hold and release to charge   X: Shoot / Tackle   Switch: LB", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color.WHITE)
