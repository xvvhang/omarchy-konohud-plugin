# Changelog

## 1.1.0 — 2026-12-11

- Match built-in `omarchy.workspaces` behavior in the HUD: display monitor-local
  slots 1–5 plus occupied and guest workspaces, render the active workspace as its
  current layout glyph (`dwindle` / `floating` / `scrolling`) with live state-file
  watching, and keep empty inactive slots at 50% opacity.

## 1.0.0 — 2026-12-11

- Initial release of Konohud (`konochi.konohud`), a standalone hidden-bar floating HUD
  plugin for Omarchy.
- Add borderless divider-free floating pill matching the bar's `opaque`, `glassy`, or
  `none` look and Hyprland blur across horizontal and vertical bars.
- Support six selectable and reorderable modules in the bar configuration panel:
  `workspace` (simple monitor-local numbers), `date`, `weather`, `nightlight`,
  `silent`, and `caffeine`.
- Align default date/time formats with `omarchy.clock` (including ISO week `ww` and
  seconds-aware refresh) and align weather units with `omarchy.weather` and Omarchy
  location/locale rules.
