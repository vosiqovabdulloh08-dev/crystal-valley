# Crystal Valley (Долина кристаллов)

A first-person 3D action game. Find 5 glowing crystals in a mountain valley, dig two of them out of a hill, fight off skeletons with fireballs and bring everything back to the altar.

**Created by Abdulloh** ([@vosiqovabdulloh08-dev](https://github.com/vosiqovabdulloh08-dev))

![The valley](docs/valley.jpg)

## Download and play

1. Open [Releases](../../releases/latest) and download `CrystalValley-Windows.zip`.
2. Unpack the whole archive.
3. Run `CrystalValley.exe`.

Windows may show a blue "Unknown publisher" window, because the game has no paid signature. Press "More info", then "Run anyway".

The game runs on 64-bit Windows and needs a graphics card with Vulkan. The text in the game is in Russian.

## Controls

| Key | Action |
|---|---|
| WASD | Walk |
| Mouse | Look around |
| Shift | Run |
| Space | Jump |
| Left mouse button | Throw a fireball |
| F | Dig the brown hill |
| R | Start again |
| Esc | Quit |

## What is inside

- 5 crystals. Three stand in the valley, two are buried inside the brown hill.
- A hill you can really dig: every fireball or press of F cuts a hole in it.
- Skeletons that find their way around walls and trees to reach you.
- Crates that fall and scatter when a fireball explodes next to them.
- You win when you return to the altar with all 5 crystals. You lose when your health runs out.

| Explosion | Digging the hill |
|---|---|
| ![](docs/explosion.jpg) | ![](docs/hill.jpg) |

## How it works

1. **The valley is built when the game starts.** `main.gd` uses a noise function (smooth random numbers) to get the height of every point. The random seed is fixed, so the valley is the same every time.
2. **Terrain3D** turns those heights into ground with grass and rocks, and paints stone on the steep slopes.
3. **Voxel Tools** makes the hill out of voxels, which are small blocks of space that are either "earth" or "air". Digging removes a ball of earth, and the surface is rebuilt around the hole.
4. **A navigation map** marks where skeletons can walk. Each skeleton asks it for a path to the player.
5. **Jolt Physics** moves the crates. An explosion pushes every crate closer than 6 metres.
6. **Effekseer** plays the flashes for explosions, hits, pickups and victory.

## How it was made

| | |
|---|---|
| Date | 16 December 2026 |
| Engine | [Godot](https://godotengine.org/) 4.8, Forward Plus renderer |
| Language | **GDScript**, about 1,000 lines, plus a small sky shader |
| Terrain | [Terrain3D](https://github.com/TokisanGames/Terrain3D) 1.1.0 |
| Digging | [Voxel Tools](https://github.com/Zylann/godot_voxel) |
| Effects | [Effekseer](https://github.com/effekseer/EffekseerForGodot4) 1.80 |
| Physics | Jolt Physics, built into Godot |
| Models, sounds, music | Free CC0 files by Kenney, Kay Lousberg, Juhani Junkala and ambientCG, see [CREDITS.md](CREDITS.md) |

The win, lose and digging sounds are made in code.

### Where to look in the code

| File | What it does |
|---|---|
| `main.gd` | The world and the rules: valley, trees, walls, crystals, winning and losing |
| `tools.gd` | Everything that uses the add-ons: terrain, digging, paths, effects |
| `player.gd` | Walking, camera, shooting, digging |
| `enemy.gd` | Skeletons |
| `fireball.gd` | The fireball |
| `sound.gd` | Sounds and music |
| `autotest.gd` | A bot that plays the game and runs 15 checks |

### Open the project

Open the folder in Godot 4.8 on Windows. Only the Windows files of the add-ons are included, to keep the download small. For another system, install the add-ons from their own pages.

To run the bot, start the game like this. The results and screenshots go to the folder you name:

```
CrystalValley.exe -- --autotest C:/some/folder
```
