# Sensible Soccer Prototype

A small Godot 4 arcade-football prototype for Windows, using an Xbox controller as the primary input.

## Controls

| Action | Xbox controller | Keyboard |
| --- | --- | --- |
| Move | Left stick | WASD |
| Pass | A | Space |
| Lob pass | B | B |
| Through ball | Y | T |
| Shoot | X | X |
| Switch player | LB | Tab |
| Tackle opponent (when defending) | Hold X | Hold E |

Open `project.godot` in Godot 4 and run the project. The prototype includes two blue players, a red defender that chases the ball and can shoot at the blue goal, and scoring for both sides. Passes target the other blue player; control switches to them when they receive the ball or when you press LB. Hold X near the defender while they have the ball to tackle; X shoots when your team has possession. Tackling now works throughout the button hold and gives the opponent a brief recovery period after a successful tackle.
