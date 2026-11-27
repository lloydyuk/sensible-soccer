extends SceneTree


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var game: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await process_frame

	game.set("player_position", Vector2(200.0, 270.0))
	game.set("teammate_position", Vector2(400.0, 270.0))
	game.call("_kick", "pass", 0.0)

	var delta := 1.0 / 60.0
	var kick_position: Vector2 = game.get("ball_position")
	for _frame in range(6):
		game.set("player_position", game.get("player_position") + Vector2(250.0 * delta, 0.0))
		game.call("_physics_process", delta)
	assert(game.get("ball_position").distance_to(kick_position) > 10.0, "The kicked ball did not continue moving.")

	for _frame in range(54):
		game.set("player_position", game.get("player_position") + Vector2(250.0 * delta, 0.0))
		game.call("_physics_process", delta)

	assert(game.get("ball_owner") == -1, "The running passer reclaimed their pass instead of leaving it in play.")
	assert(game.get("ball_velocity").length() == 0.0, "The pass should have slowed down naturally during the test.")

	game.set("ball_pickup_grace_time", 0.0)
	game.set("kicker_reacquire_time", 0.0)
	game.set("teammate_position", game.get("ball_position") + Vector2(10.0, 0.0))
	game.call("_update_ball", delta)
	assert(game.get("ball_owner") == 1, "The teammate could not receive the pass.")

	print("Pass reacquire regression test passed.")
	quit(0)
