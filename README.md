<h1 align="center">Penguin Escape</h1>
<p align="center"><strong>Break the ice. Rescue your mother.</strong></p>
<p align="center">
  <img alt="8086 Assembly" src="https://img.shields.io/badge/Assembly-Intel%208086-00B8D4">
  <img alt="MASM 5.00" src="https://img.shields.io/badge/Assembler-MASM%205.00-555555">
  <img alt="CGA" src="https://img.shields.io/badge/Graphics-CGA-E040FB">
  <img alt="DOSBox" src="https://img.shields.io/badge/Emulator-DOSBox%200.74--3-555555">
</p>

## Overview

Penguin Escape is a single-player Arkanoid-style arcade game written in Intel 8086 assembly language. I developed this game as my Computer Architecture final project in 2026, adapting the movement and collision concepts from an 8086 Pong tutorial.

The player controls a paddle to destroy 30 ice blocks and free the baby penguin's mother. Each destroyed block adds 10 points, and the game ends in victory at 300 points or in defeat when all three lives are lost.

## Video demonstration

[Watch the project presentation and gameplay on YouTube](https://youtu.be/3Mt1Fex3Nk8)

The video covers gameplay, collision detection, power-ups, CGA graphics, PC Speaker sound, the main assembly procedures, and the technical challenges of the implementation.

## Screenshots

| Main menu | Initial gameplay |
| :---: | :---: |
| ![Main menu](assets/01_menu.png) | ![Initial gameplay](assets/02_gameplay_initial.png) |
| **Ice cracks and collisions** | **Falling power-up** |
| ![Ice cracks and collisions](assets/03_gameplay.png) | ![Falling W power-up](assets/04_powerup_drop.png) |
| **Wide paddle** | **Double ball** |
| ![Wide paddle](assets/05_wide_paddle.png) | ![Double ball](assets/06_double_ball.png) |
| **Victory** | **Game over** |
| ![Victory with 300 points](assets/07_victory.png) | ![Game over](assets/08_game_over.png) |

## Game features

- Three rows of ten destructible ice blocks, with visual cracks on adjacent blocks.
- Three lives, score tracking, and manual ball launch.
- Wall, paddle, brick and ball-to-ball collision handling.
- Paddle rebounds with different horizontal velocities depending on the impact position.
- Randomly generated falling power-ups and an on-screen countdown.
- Animated mother penguin, four baby penguin expressions and a rescue sequence.
- CGA graphics at 320 × 200 with four colors: black, cyan, magenta and white.
- Five PC Speaker tones for rebounds, ice destruction, life loss, power-up collection and victory.
- Main menu, victory and defeat screens, restart and exit options.

## Power-ups

| Power | Effect | Duration |
| --- | --- | --- |
| W — Wide | Increases the paddle width from 48 to 80 pixels. | Approximately 15 seconds |
| D — Double | Adds a magenta second ball with independent movement and collisions. | Approximately 15 seconds; ends early if either ball is lost |

During the double-ball effect, losing one ball does not deduct a life while the other remains in play.

## Controls

| Key | Action |
| --- | --- |
| K | Start from the main menu |
| Left / Right arrow | Move the paddle |
| Space | Launch the ball |
| R | Restart from the result screen |
| M | Return to the main menu from the result screen |
| Esc | Exit |

## Build and run

### Run the game (no assembly required)

The repository includes the compiled DOS executable, [`PENGUIN.EXE`](PENGUIN.EXE). It runs in [DOSBox](https://www.dosbox.com/); no assembler or linker is required to play.

Download or clone the repository and extract it to a folder such as `C:\PENGUIN`. In DOSBox, mount that folder and run:

```dos
mount c C:\PENGUIN
c:
cycles 3000
penguin.exe
```

Adjust the host folder path to match your installation. I tested the game in DOSBox 0.74-3 at 3000 CPU cycles with PC Speaker sound enabled.

### Assemble from source

To rebuild the game, use Microsoft Macro Assembler 5.00 (`MASM.EXE`) and a compatible DOS Microsoft Linker (`LINK.EXE`). These external tools are not distributed in this repository; use a legally obtained copy and make both programs available in the mounted folder or on the DOS PATH.

Run the included build script:

```dos
build.bat
penguin.exe
```

Alternatively, assemble and link manually:

```dos
masm penguin.asm;
link penguin.obj;
penguin.exe
```

MASM generates `PENGUIN.OBJ`, and LINK generates `PENGUIN.EXE`.

### Repository structure

| File | Purpose |
| --- | --- |
| [`PENGUIN.ASM`](PENGUIN.ASM) | Complete, documented 8086 assembly source |
| [`PENGUIN.EXE`](PENGUIN.EXE) | Compiled DOS game |
| [`BUILD.BAT`](BUILD.BAT) | Assembly and linking commands |
| `assets/` | Screenshots captured during gameplay |
| `README.md` | Project documentation |

## Technical implementation

| Component | Main procedures |
| --- | --- |
| Game state and initialization | `MAIN`, `START_NEW_GAME` |
| Input and movement | `READ_INPUT`, `MOVE_PADDLE`, `MOVE_BALL` |
| Collision detection | `CHECK_BRICK_COLLISION`, `CHECK_PADDLE_COLLISION` |
| Score, lives and HUD | `LOSE_LIFE`, `DRAW_HUD`, `DRAW_SERVE_HINT` |
| Ice cracks | `CRACK_NEIGHBORS`, `MARK_CRACK`, `DRAW_CRACK` |
| Power-ups | `TRY_SPAWN_POWER`, `ACTIVATE_POWERUP`, `UPDATE_POWER_TIMER` |
| Two-ball physics | `SWAP_BALLS`, `UPDATE_BALLS`, `CHECK_BALLS_COLLISION` |
| Graphics | `DRAW_RECTANGLE`, `DRAW_MAMA_BAND` |
| Character animation | `SET_BABY_MOOD`, `UPDATE_MAMA`, `RESCUE_MAMA` |
| Sound | `SOUND_PLAY`, `SOUND_UPDATE`, `SOUND_STOP` |

The graphics engine uses BIOS interrupt `INT 10h` for rectangles and direct writes to CGA video memory at segment `B800h` for character animations. Packed pixel data allows four pixels per byte. The animation renderer uses `REP STOSW` and `REP MOVSB` to clear and copy rows.

Keyboard input uses `INT 16h`. The main loop uses DOS time services (`INT 21h`), while power-up durations, character animations and sounds use BIOS clock ticks (`INT 1Ah`). Sound is generated through PIT channel 2 and the PC Speaker using I/O ports `43h`, `42h` and `61h`.

## Modifications to the original tutorial

I replaced the opposing Pong paddle with a grid of ice blocks and adapted the game to a single-player rescue objective. I implemented the life system, brick destruction, score tracking and two temporary power-ups.

For the double-ball mechanic, I reused the existing movement routine by exchanging the two sets of ball data with `XCHG`, moving the second ball and restoring the original order. This avoids duplicating the main physics algorithm.

I also implemented the penguin artwork, timed walking animation, emotional feedback, visual ice cracks, cage opening and final reunion. The direct CGA memory renderer reduces the overhead of drawing the animated characters one pixel at a time.

## Reference

The project builds on concepts from Programming Dimension's [8086 Assembly — Pong tutorial and source code](https://github.com/programmingdimension/8086-Assembly-Pong).

Developed as a Computer Architecture final project, 2026.
