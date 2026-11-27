# Sensible Soccer Prototype

A small Godot 4 arcade-football prototype for Windows, using an Xbox controller as the primary input.

## Controls

| Action | Xbox controller | Keyboard |
| --- | --- | --- |
| Move | Left stick | WASD |
| Pass (tap for short, hold and release for longer) | A | Space |
| Lob pass (tap for short, hold and release for longer) | B | B |
| Through ball (tap for short, hold and release for longer) | Y | T |
| Shoot | X | X |
| Switch player | LB | Tab |
| Tackle opponent (when defending) | Hold X | Hold E |

Open `project.godot` in Godot 4 and run the project. The prototype includes two blue players and a red defender that carries toward the blue goal, looks for a clear shooting lane, and adjusts its route to avoid nearby blue players before shooting. Opponent passing can be added when more red players are on the pitch. Passes target the other blue player; control switches to them when they receive the ball or when you press LB. Tap A, B, or Y for a short pass, or hold and release for more power; a meter above the selected player shows the charge. Hold X near the defender while they have the ball to tackle; X shoots when your team has possession. Tackling works throughout the button hold and gives the opponent a brief recovery period after a successful tackle.

Run the pass-reacquire regression check with `godot --headless --path . --script res://tests/test_pass_reacquire.gd`.
