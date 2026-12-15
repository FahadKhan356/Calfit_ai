# Calfit AI — VOLT Design System

Calfit AI is a separate app built from the FitFuel/Nibblo codebase. **Every feature and all
business logic stay exactly the same; only the visual layer is new.**

## Direction
Athletic, modern, simple. Think Nike Training Club / Whoop / Strava: dark-first, one loud
accent, big condensed scoreboard numbers, flat cards, lots of breathing room, no soft
purple glows, no glassmorphism, no heavy shadows, no multi-colour gradients.

## Tokens — `lib/core/theme/cf_tokens.dart`
```dart
final c = context.cf;   // CFPalette for current brightness
```
| Token | Use |
|---|---|
| `c.bg` | Scaffold background (dark `#0A0A0B`, light `#F2F2EE`) |
| `c.surface` | Cards |
| `c.surfaceAlt` | Inner tiles, input fills, icon wells |
| `c.surfaceHigh` | Pressed/active neutral, disabled fill |
| `c.border` / `c.borderSubtle` | 1px card borders, dividers |
| `c.text` / `c.textMuted` / `c.textFaint` | Text hierarchy |
| `c.accentText` | Volt-family colour safe for TEXT/ICONS on surfaces (volt in dark, deep olive in light) |
| `c.track` | Progress ring/bar background |
| `CF.volt` + `CF.onVolt` | Brand accent fill + its foreground (black). **Never put white text on volt.** |
| `CF.protein / carbs / fat / water / burn / weight / streak / xp` | Fixed metric colours, use consistently |
| `CF.success / warning / error` | Status |
| `CF.rCard 22`, `CF.rTile 16`, `CF.rButton 16`, `CF.pagePad 20` | Geometry |

Legacy `AppDarkColors.*`, `AppColors.*` are remapped to this palette, but new/redesigned
code must use `context.cf` / `CF`. Remove per-file `const Color kPurple = …` style constants
and hardcoded indigo/purple hex values (`0xFF6366F1`, `0xFF5B4EE8`, `0xFF8F5BFF`, `0xFF818CF8`…).

## Typography — `CFType`
- `CFType.number(size)` — Barlow Condensed numerals for every metric (kcal, grams, ml, kg, reps, streaks).
- `CFType.display(size)` — condensed heavy headlines; pass UPPERCASE strings.
- `CFType.label()` — small uppercase eyebrow labels with tracking ("TODAY", "PROTEIN").
- `CFType.title(size)` / `CFType.body(size)` — Inter for UI text.

## Components — `lib/shared/widgets/cf_widgets.dart`
`CFCard`, `CFPressable`, `CFLabel`, `CFSectionHeader`, `CFButton` (primary/dark/outline/ghost),
`CFIconButton`, `CFScreenHeader` (pushed screens), `CFRing`, `CFBar`, `CFChip`, `CFStat`,
`CFIconBadge`, `CFTag`, `CFListRow`, `CFSheetHandle`, `CFEmptyState`.

## Layout rules
- Page padding 20, gap 12 between cards, 24–28 between sections.
- Pushed screens: `CFScreenHeader(title: 'WATER', subtitle: 'Hydration')` instead of a centered AppBar.
- Primary CTA: full-width volt `CFButton`, 56 tall, uppercase label.
- Bottom sheets: `c.surface`, top radius 28, `CFSheetHandle`.
- Icons: Material *rounded* icons; icon wells use `CFIconBadge` or `c.surfaceAlt`.
- Motion: short (150–300ms) and purposeful; press-scale via `CFPressable`; rings/bars animate in.
- Must look correct in **both** dark and light mode.

## Hard rules for redesign work
1. Do not change state management, blocs, services, repositories, routes, navigation targets,
   data flow, validation, analytics calls or any business logic. Only widget trees & styling.
2. Every button/tap target that existed must still exist and call the same callback.
3. Keep public widget constructors/APIs used by other files unchanged.
4. No new packages.
