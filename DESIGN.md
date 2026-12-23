# GuardianTrack Design System (`DESIGN.md`)

> Aesthetic Direction: **Precision Field Instrument** — inspired by Swiss topographic survey sheets, Garmin inReach safety tools, and crisp engineering control rooms. Calm, trustworthy, immediately scannable under stress, and completely free of generic SaaS or AI-template chrome.

---

## 1. Two-Pass Design Plan & Critique

### Core Palette (Light & Dark)
Grounded drafting-paper neutrals paired with **one restrained signature accent** (Survey Pine), plus functional semantic status colors used strictly with icons and text labels:

| Token | Light Mode | Dark Mode | Role |
|---|---|---|---|
| `canvas` | `#F5F6F4` | `#0E1110` | App scaffold & workspace background |
| `surface` | `#FFFFFF` | `#151A18` | Primary sheets, sidebars, dialogs |
| `sunken` | `#ECEEEB` | `#1C221F` | Segmented tracks, inline readouts, subtle wells |
| `border` | `#D7DBD6` | `#262E2A` | 1px hairline structural dividers & borders |
| `borderStrong` | `#B9C0B7` | `#38433D` | Interactive inputs, focused/hovered frames |
| `ink` | `#111613` | `#ECEFED` | Primary headings, labels, active values |
| `inkSecondary` | `#4C554F` | `#A6B0AA` | Body text, descriptions |
| `inkMuted` | `#68726B` | `#88938D` | Helper copy, timestamps (≥4.5:1 contrast on surface) |
| `accent` (**Survey Pine**) | `#0B6E5B` | `#34C6A6` | Primary action, selected states, route line, focus ring |
| `accentSoft` | `#E3F1ED` | `#14302A` | Subtle tint for active chips and selected rows |
| `statusOnline` | `#157347` | `#47C483` | Active online connection |
| `statusOffline` | `#8F5E00` | `#E3B341` | Offline / stale cache |
| `statusSms` | `#0B5E8A` | `#58B4E3` | Cellular SMS location fix |
| `statusDanger` | `#B42318` | `#F26D61` | SOS emergency, destructive actions, rejected SMS |

### What Was Removed from the Previous UI (Critique)
- Removed default blue-black/indigo dark mode (`#0B1120` / `#0F172A`) and purple/sky-heavy dual accents → replaced with neutral matte stone/charcoal (`#0E1110` / `#F5F6F4`) and a single **Survey Pine** accent.
- Removed the decorative `navy → teal` hero gradient card on Tracker Home → replaced with a flat, crisp instrument readout separated by 1px hairline rules and a semantic left-edge status bar.
- Removed floating glassmorphism (`alpha 0.92..0.94` + heavy `elevation: 4`) on the map → replaced with solid opaque `surface` overlays framed by 1px `border` hairlines and zero/minimal shadow.
- Removed uniform `BorderRadius.circular(18..24)` everywhere → enforced a strict 3-step radius hierarchy (`4px`, `6px`, `10px`).
- Removed nested "box inside box inside box" card grids and rounded tinted icon squares on every list item → replaced with hairline-divided rows, open whitespace, and unboxed semantic icons.
- Removed ALL-CAPS tracked eyebrows (`FAMILY CIRCLE (2)`) and excessive `•` middle-dot metadata strings → replaced with plain sentence-case labels and structured tabular spacing.

---

## 2. Typography Scale

Primary family: Platform default sans-serif (clean geometric/humanist legibility across Android and Web without external font latency).  
Numeric rule: **All telemetry values** (coordinates, battery %, accuracy, speed, distance, timestamps, and step indices) **must** use `FontFeature.tabularFigures()` via `AppTypography.numeric(...)` so live updates never jitter horizontally.

| Role | Size | Weight | Tracking | Line Height | Usage |
|---|---|---|---|---|---|
| `display` | `28` | `w700` | `-0.8` | `1.15` | Onboarding headline, primary device state |
| `titleLarge` | `20` | `w700` | `-0.4` | `1.2` | Top bar title, section lead |
| `titleMedium` | `16` | `w600` | `-0.2` | `1.3` | Group headings, dialog titles |
| `titleSmall` | `14` | `w600` | `-0.1` | `1.35` | Row titles, button labels |
| `body` | `14` | `w400` | `0` | `1.45` | Prose, instructions, notices (<75 chars/line) |
| `caption` | `12` | `w400` | `0` | `1.35` | Helper text, timestamps, secondary metadata |
| `metricLarge` | `22` | `w700` | `-0.4` | `1.15` | Primary telemetry readouts (`tabularFigures`) |
| `metricSmall` | `13` | `w600` | `0` | `1.25` | Coordinates, battery %, speed (`tabularFigures`) |

---

## 3. Spacing, Radii & Elevation

### Spacing Scale (`AppSpacing`)
Strict 4px base grid — no arbitrary values:
- `xs = 4` · `sm = 8` · `md = 12` · `lg = 16` · `xl = 20` · `x2l = 24` · `x3l = 32`

### Border Radius Scale (`AppRadii`)
- `xs = 4` — status tags, micro indicators, map control corners
- `sm = 6` — buttons, inputs, segmented controls, inner rows
- `md = 10` — primary panels, sheets, dialogs, hero media frame
- `pill = 999` — live dot/badge chips only

### Elevation Rules
- **Default surface elevation: `0`.** Use `1px` `border` hairline rules to define structure.
- **Overlays on top of map canvas only:** `elevation: 0` or `1` with opaque `surface` fill and `1px` `border` (no blurred glass, no glowing colored shadows).

---

## 4. Layout Blueprints

### Role Selection Screen
```text
Desktop (>=760px):
[ Brand mark  GuardianTrack ]                      (quiet top strip)
---------------------------------------------------------------------
[ Headline + 1-line purpose ]     |  [ Hero illustration (10px)  ]
[ Parent / Viewer row   (action) ]|
[ ---------------------- hairline ]
[ Child / Tracker row   (action) ]
[ Transparency notice line       ]
```
Left-aligned asymmetric editorial split on desktop; tight vertical stack on mobile.

### Tracker Mode (Android)
```text
[ Top bar: GuardianTrack   Checklist | Settings ]
[ Status strip (solid surface, 4px semantic left edge) ]
  ● Location sharing active        [ 84% ]
  Parent +92300...  ·  Notification active
  [ Pause sharing ]   [ Sync now ]
-------------------------------------------------------
[ Inline 4-cell hairline telemetry ledger (no 4 boxes!) ]
  Last fix   | Queue   | Accuracy | Retention
-------------------------------------------------------
[ SOS alert (danger solid) ]  [ I'm safe check-in ]
-------------------------------------------------------
[ Hairline list: Device ID, Vivo checklist, Pair QR, Safe zones, Audit log ]
-------------------------------------------------------
[ Messages from guardian (hairline list with empty state guidance) ]
```

### Viewer Command Dashboard (Web & Tablet)
```text
[ Top bar: Brand | Device status | Demo | Theme | History | Settings ]
----------------------------------------------------------------------
[ 360px Sidebar (hairline border) ] | [ Full-bleed Map Canvas        ]
  Family circle (hairline list)     |   [ Solid HUD strip (top-left) ]
  [ Overview | Timeline | Alerts ]  |   [ Layer switcher (top-right) ]
  Tabular telemetry ledger          |   [ Pulsing live pin + route   ]
  Route playback scrubber           |   [ Zoom / Fit / Recenter      ]
  Primary SMS + Alert + CSV actions |
  Quiet security status line        |
```

---

## 5. Component States
Every interactive component defines clear, accessible states:
- **Default:** High-contrast ink on `surface`, 1px `border`.
- **Hover / Focus:** Subtle `sunken` tint shift and crisp `accent` focus border (`1.5px`) for keyboard users.
- **Pressed / Active:** `accentSoft` fill with `accent` border/text and clear selected indicator.
- **Disabled:** 45% opacity, no interactive hover response.
- **Empty:** Direct, actionable guidance naming the exact next button to press (no vague filler).
- **Loading:** Inline progress indicator matching button foreground contrast without collapsing layout height.
- **Error / Alert:** Plain-language `statusDanger` banner/text with icon explaining what happened and how to fix it.

---

## 6. Motion & Copy Rules
- **Motion:** Reserve continuous animation for **one** focal element — the live pulsing device pin on the map. Use short (`150–200ms`) state transitions only in direct response to user actions.
- **Copy:** Plain verbs, active voice, sentence case. No filler marketing phrases, no emojis in chrome, no appended `→` arrows on button labels. Keep consistent vocabulary across button → toast (`Save settings` → `Settings saved`).
