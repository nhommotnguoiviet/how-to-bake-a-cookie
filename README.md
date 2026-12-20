# How to Bake a Cookie

A small Baba-style grid puzzle about baking a cookie, made in Godot 4.8.

**Play it: https://epikaveragenoob.itch.io/how-to-bake-a-cookie**

## How to play

1. Push **butter, sugar, egg and flour** into the **blender** to make **dough**.
2. Push the dough into the **fire** to get a **cookie**.
3. Push the cookie into the **customer**.

Raw ingredients burn in the fire. Later levels add **gravity** (items fall; eggs and cookies break from drops of 3+ cells) and **conveyor belts**.

| Action | Keys |
| --- | --- |
| Move / push | WASD or arrows |
| Undo | Z |
| Restart | R |
| Pause | P or Esc |

## Development

Open the project in Godot 4.8 and press F5. Levels are scenes in `src/scenes/game/levels/`, listed in `main.tscn`. The rules live in `src/scripts/level.gd`. Set `gravity = true` on a level to enable gravity and belts.

## Credits

Sound effects by [Kenney](https://www.kenney.nl). Font: Pixelify Sans (OFL).
