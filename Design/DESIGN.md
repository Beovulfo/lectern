# Lectern design: Midnight

Lectern's UI style. Adapted from the Linear analysis in [awesome-design-md](https://github.com/VoltAgent/awesome-design-md) and recoloured with the logo's Valencian blue, red and yellow. Chosen over a light "Daylight" style and a black "Senyera Stripe" style.

![Player screen mockup](player-midnight.png)

The mockup also shows an "Ask about this" button. That feature is planned, not built.

## Principles

- **Dark and quiet.** Long listening, often at night, in earbuds. The screen should never compete with the audio.
- **One accent.** Senyera yellow is the only colour in the chrome. The artwork (the logo) carries the blue and red.
- **Hairlines, not shadows.** Panels are one step above the canvas with a 1 pt border. The only shadow sits under the artwork.
- **System type.** SF Pro, semibold titles with slight negative tracking, regular body, tabular digits for times.

## Colour tokens

Defined in `App/DesignSystem/Theme.swift`. Change both together.

| Token | Hex | Use |
| --- | --- | --- |
| `canvas` | `#05070D` | Screen background |
| `glow` | `#0D1A3A` | Radial navy glow at the top of the screen |
| `panel` | `#0C111C` | List rows, sheets |
| `hairline` | `#232B3D` | 1 pt borders, pressed panel |
| `track` | `#1A2132` | Progress track, dividers |
| `ink` | `#F3F5F9` | Titles, play button fill |
| `inkMuted` | `#D0D6E0` | Control labels, list text |
| `inkSubtle` | `#8A93A6` | Meta text, times, footer |
| `accent` | `#FCDD09` | Progress fill, tint, finished marks, transcript line marker |
| `deep` → `deepEnd` | `#0B4FB8` → `#002560` | Player tile gradient |
| `signal` | `#E4232B` | Bars of the Lectern mark in the player tile (outlined in `accent`) |

Every palette in Appearance sets its own `deep`, `deepEnd` and `signal`, so the player follows the chosen look. The values above are Midnight's.

## Shapes and sizes

| Element | Spec |
| --- | --- |
| Artwork | max 260 pt, 16 pt corners, hairline border, shadow 50% black, radius 20, y 16 |
| Skip buttons | `gobackward.10` / `goforward.10` glyphs, 30 pt, `ink`, no shape. Taps add up and holding repeats (`buttonRepeatBehavior`); a run shows its total ("−30 s") in `accent` above the arrow |
| Player controls | Chapter strip (6 pt) under the title, with the Chapters icon before it. One bottom row: Bookmark · −10 · Play · +10 · Record. Clip, Notes as small icons above the scrub bar (bookmark jumps on the left). Scrub bar 6 pt; topic pieces 7 pt, the playing one 9 pt, topic name under it. Icons only, no labels (name on hover via `.help`, and for VoiceOver); light weight |
| Play / pause | 72 pt circle, `ink` fill, `canvas` glyph, scales to 94% when pressed |
| Record | `mic` line glyph, 28 pt, `accent`, no shape; `mic.fill` in red while recording; glows in Recall / Lectern mode |
| Transcript | Spotlight: current line `title2` semibold `ink`; neighbours `inkSubtle` 60%, further lines 30%; serif; no marker |
| Screen padding | 22 pt horizontal |

## Don'ts

- No warm cream or amber tones.
- No second accent colour in controls. Red (`signal`) stays in the Lectern mark.
- No gradients on controls. Gradients: the background glow and the player tile.
- No shapes around buttons. Toolbar items, skips, the player dock and text buttons are plain glyphs or text (toolbar items hide their Liquid Glass with `.sharedBackgroundVisibility(.hidden)`). Play is the only round shape. The system back button keeps its iOS glass.
- No cards or boxes around content on the player: the transcript and the controls sit on the background.
