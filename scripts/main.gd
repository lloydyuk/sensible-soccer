extends Node2D

const FIELD := Rect2(40.0, 40.0, 880.0, 460.0)
const PLAYER_SPEED := 250.0
const BALL_FRICTION := 260.0
const GOAL_TOP := 220.0
const GOAL_BOTTOM := 320.0

var player_position := Vector2(260.0, 270.0)
var ball_position := Vector2(288.0, 270.0)
var ball_velocity := Vector2.ZERO
var ball_height := 0.0
var ball_vertical_velocity := 0.0
var player_has_ball := true
var score := 0


func _physics_process(delta: float) -> void:
	var movement := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	player_position += movement * PLAYER_SPEED * delta
	player_position.x = clampf(player_position.x, FIELD.position.x + 18.0, FIELD.end.x - 18.0)
	player_position.y = clampf(player_position.y, FIELD.position.y + 18.0, FIELD.end.y - 18.0)

	if player_has_ball:
		ball_position = player_position + Vector2(28.0, 0.0)
		_try_kick()
	else:
		_update_ball(delta)

	queue_redraw()


func _try_kick() -> void:
	if Input.is_action_just_pressed("pass"):
		_kick(420.0, 0.0)
	elif Input.is_action_just_pressed("lob_pass"):
		_kick(350.0, 280.0)
	elif Input.is_action_just_pressed("through_ball"):
		_kick(500.0, 0.0)
	elif Input.is_action_just_pressed("shoot"):
		_kick(700.0, 0.0)


func _kick(speed: float, lift: float) -> void:
	var direction := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if direction.length_squared() < 0.01:
		direction = Vector2.RIGHT
	elif Input.is_action_just_pressed("through_ball"):
		direction = (direction + Vector2.RIGHT * 1.5).normalized()

	player_has_ball = false
	ball_position = player_position + direction * 30.0
	ball_velocity = direction.normalized() * speed
	ball_vertical_velocity = lift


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
		score += 1
		player_position = Vector2(260.0, 270.0)
		player_has_ball = true
	elif ball_position.x < FIELD.position.x:
		ball_velocity.x *= -0.75
		ball_position.x = FIELD.position.x
	elif ball_position.x > FIELD.end.x:
		ball_velocity.x *= -0.75
		ball_position.x = FIELD.end.x

	if ball_height <= 12.0 and ball_position.distance_to(player_position) < 34.0:
		player_has_ball = true
		ball_velocity = Vector2.ZERO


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

	draw_circle(player_position, 14.0, Color(0.15, 0.42, 0.95))
	draw_circle(player_position + Vector2(-4.0, -3.0), 4.0, Color(0.95, 0.95, 1.0))
	var drawn_ball := ball_position - Vector2(0.0, ball_height)
	draw_circle(drawn_ball + Vector2(2.0, 3.0), 7.0, Color(0.0, 0.0, 0.0, 0.25))
	draw_circle(drawn_ball, 6.0, Color.WHITE)
	draw_circle(drawn_ball, 2.0, Color(0.12, 0.12, 0.12))

	draw_string(ThemeDB.fallback_font, Vector2(28.0, 30.0), "BLUE  %d  -  0  RED" % score, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color.WHITE)
	draw_string(ThemeDB.fallback_font, Vector2(320.0, 525.0), "Move: Left Stick   Pass: A   Lob: B   Through: Y   Shoot: X", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color.WHITE)
