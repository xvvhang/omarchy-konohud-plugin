# Konohud

Configurable floating hidden-bar HUD plugin for Omarchy (`konochi.konohud`).

When the bar is hidden, Konohud displays a centered, borderless floating pill along the bar edge matching the bar's `opaque`, `glassy`, or `none` background style. Clicking the bar icon opens a panel to enable/disable modules and reorder them.

## Install

```sh
omarchy plugin add https://github.com/xvvhang/omarchy-konohud-plugin --enable
```

## Modules

- **Workspaces**: Mirrors built-in `omarchy.workspaces` (slots 1–5 plus occupied and guest workspaces, active slot rendered as its layout glyph, empty inactive slots at 50% opacity).
- **Date & Time**: Localized date and time following Omarchy's active language.
- **Weather**: Current weather icon and temperature using `~/.local/state/omarchy/settings/weather.json`, Omarchy Geo, Open-Meteo, and wttr.in.
- **Nightlight**: Appears when Hyprsunset nightlight is active (`hyprctl hyprsunset temperature`).
- **Silent Mode**: Appears when Do Not Disturb is active (`~/.local/state/omarchy/notifications/quiet.json`).
- **Caffeine**: Appears when stay-awake is active (`~/.local/state/omarchy/indicators/stay-awake`).

## Settings

Stored inline on the `konochi.konohud` entry in `~/.config/omarchy/shell.json`:

- `enabled` (`boolean`, default `true`): Enable or disable the floating HUD.
- `items` (`string[]`): Enabled module IDs (`workspace`, `date`, `weather`, `nightlight`, `silent`, `caffeine`).
- `order` (`string[]`): Display order of all module IDs.
- `dateFormat` (`string`, default `""`): Horizontal HUD date format (when empty, follows `omarchy.clock`).
- `verticalDateFormat` (`string`, default `""`): Vertical HUD date format (when empty, follows `omarchy.clock`).
- `weatherUnit` (`"" | "metric" | "imperial"`, default `""`): Optional unit override (when empty, follows `omarchy.weather` and Omarchy's location/locale rules).
- `weatherRefreshMinutes` (`number`, default `15`, min `5`): Weather refresh interval.

## Verification

```sh
node ~/.config/omarchy/plugins/konochi.konohud/test_hud_model.cjs
omarchy plugin validate ~/.config/omarchy/plugins/konochi.konohud
omarchy-shell konochi.konohud status
```
