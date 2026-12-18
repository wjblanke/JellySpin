# Jellyspin

A rotate-the-world jelly puzzle platformer for macOS, written in Swift with SpriteKit.

You don't move the jelly. You spin the world around it and let gravity roll it where it needs to go. Collect every starseed in a level to open the portal, then reach the portal before the clock runs out.

## Requirements

- macOS 13 (Ventura) or later
- Xcode or the Xcode Command Line Tools (for `swiftc`)

## Build and run

```sh
./build.sh
open Jellyspin.app
```

`build.sh` compiles `Sources/main.swift` into `Jellyspin.app`, copies in `Info.plist`, and ad-hoc signs the bundle.

## Controls

| Key | Action |
|---|---|
| ← / → | Spin the world |
| ↑, Space or W | Jump |
| ↓ | Squish (tap to shrink briefly and fit through tight gaps) |
| A | Split the jelly into two smaller pieces |
| S (hold) | Pull the pieces back together and merge them |
| R | Restart the level |
| Enter or Space | Start, continue to the next level, or retry |
| ⌘F | Toggle full screen |
| ⌘Q | Quit |

## Levels

1. First Tilt
2. Pull Apart
3. Thorn Garden
4. Snail Shell

Watch out for thornballs: touching one pops your jelly, and you have to retry the level.

## Adding levels

Levels are ASCII maps in the `LEVELS` array near the top of `Sources/main.swift`:

| Char | Meaning |
|---|---|
| `#` | Rock |
| `.` | Open space |
| `P` | Player start |
| `*` | Starseed |
| `x` | Thornball |
| `O` | Portal |

Each level also has a name and a time limit in seconds.
