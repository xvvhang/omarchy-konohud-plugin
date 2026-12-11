const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");

const HudModel = require("./HudModel.js");

const ROOT = __dirname;

// ---- Order & selection normalization ----
assert.deepEqual(
  HudModel.normalizeOrder(null),
  ["workspace", "date", "weather", "nightlight", "silent", "caffeine"]
);
assert.deepEqual(
  HudModel.normalizeOrder(["weather", "invalid", "weather", "date"]),
  ["weather", "date", "workspace", "nightlight", "silent", "caffeine"]
);

assert.deepEqual(
  HudModel.normalizeEnabled(undefined),
  ["workspace", "date", "weather", "nightlight", "silent", "caffeine"]
);
assert.deepEqual(HudModel.normalizeEnabled([]), []);
assert.deepEqual(
  HudModel.normalizeEnabled(["caffeine", "bogus", "caffeine", "date"]),
  ["caffeine", "date"]
);

assert.deepEqual(
  HudModel.orderedEnabledItems(["silent", "weather", "date"], ["date", "silent"]),
  ["silent", "date"]
);

assert.deepEqual(
  HudModel.toggleItem(["workspace", "date"], "weather"),
  ["workspace", "date", "weather"]
);
assert.deepEqual(
  HudModel.toggleItem(["workspace", "date"], "date"),
  ["workspace"]
);
assert.deepEqual(
  HudModel.toggleItem(["workspace"], "unknown"),
  ["workspace"]
);

assert.deepEqual(
  HudModel.moveItem(["workspace", "date", "weather", "nightlight", "silent", "caffeine"], "weather", -1),
  ["workspace", "weather", "date", "nightlight", "silent", "caffeine"]
);
assert.deepEqual(
  HudModel.moveItem(["workspace", "date", "weather", "nightlight", "silent", "caffeine"], "workspace", -1),
  ["workspace", "date", "weather", "nightlight", "silent", "caffeine"]
);
assert.deepEqual(
  HudModel.moveItem(["workspace", "date", "weather", "nightlight", "silent", "caffeine"], "caffeine", 1),
  ["workspace", "date", "weather", "nightlight", "silent", "caffeine"]
);
assert.deepEqual(
  HudModel.moveItem(["workspace", "date", "weather", "nightlight", "silent", "caffeine"], "date", 1),
  ["workspace", "weather", "date", "nightlight", "silent", "caffeine"]
);

// ---- Workspace policy (matching built-in omarchy.workspaces) ----
assert.equal(HudModel.modeGlyph("dwindle"), "\u{f14fb}");
assert.equal(HudModel.modeGlyph("scrolling"), "\u{f0765}");
assert.equal(HudModel.modeGlyph("floating"), "\u{f0536}");
assert.equal(HudModel.normalizeWorkspaceMode(" floating \n"), "floating");
assert.equal(HudModel.normalizeWorkspaceMode("invalid"), "");

const built = HudModel.buildWorkspaces(
  [
    { id: 1, name: "1", monitorName: "DP-1", windows: [{}] },
    { id: 10, name: "10", monitorName: "DP-1", windows: [{}] },
    { id: 12, name: "12", monitorName: "DP-1", windows: [{}] },
    { id: 21, name: "21", monitorName: "DP-2", windows: [{}] },
    { id: -99, name: "special:minimized", monitorName: "DP-1", windows: [{}] },
    { id: -98, name: "special:scratchpad", monitorName: "", windows: [{}] },
  ],
  "DP-1",
  0,
  3
);
assert.deepEqual(
  built.map((w) => ({
    id: w.id,
    label: w.label,
    occupied: w.occupied,
    shown: w.shown,
    isGuest: w.isGuest,
    firstGuest: w.firstGuest,
  })),
  [
    { id: 1, label: "1", occupied: true, shown: false, isGuest: false, firstGuest: false },
    { id: 2, label: "2", occupied: false, shown: false, isGuest: false, firstGuest: false },
    { id: 3, label: "3", occupied: false, shown: true, isGuest: false, firstGuest: false },
    { id: 4, label: "4", occupied: false, shown: false, isGuest: false, firstGuest: false },
    { id: 5, label: "5", occupied: false, shown: false, isGuest: false, firstGuest: false },
    { id: 10, label: "0", occupied: true, shown: false, isGuest: false, firstGuest: false },
    { id: 12, label: "2", occupied: true, shown: false, isGuest: true, firstGuest: true },
  ]
);

assert.deepEqual(
  HudModel.parseMonitorBlocks("0\tDP-1\t1\n1\tHDMI-A-1\t11\n"),
  { "DP-1": 0, "HDMI-A-1": 1 }
);

// ---- Nightlight & Silent mode parsers ----
assert.equal(HudModel.isNightlightFromOutput("4000\n"), true);
assert.equal(HudModel.isNightlightFromOutput("temperature: 4500K"), true);
assert.equal(HudModel.isNightlightFromOutput("6500\n"), false);
assert.equal(HudModel.isNightlightFromOutput(""), false);
assert.equal(HudModel.isNightlightFromOutput("Couldn't connect"), false);

assert.equal(HudModel.parseQuietJson('{"dnd":true}\n'), true);
assert.equal(HudModel.parseQuietJson('{"dnd":false}\n'), false);
assert.equal(HudModel.parseQuietJson("invalid"), false);
assert.equal(HudModel.parseQuietJson("["), false);
assert.equal(HudModel.parseQuietJson("x".repeat(70000)), false);

// ---- Weather parsing & units ----
assert.deepEqual(
  HudModel.parseLocationFile('{"name":"Shanghai","latitude":31.23,"longitude":121.47,"country":"cn"}'),
  { name: "Shanghai", latitude: 31.23, longitude: 121.47, country: "CN" }
);
assert.deepEqual(
  HudModel.parseLocationFile('{"name":"Bad","latitude":999,"longitude":0}'),
  { name: "Bad", latitude: null, longitude: null, country: "" }
);
assert.equal(HudModel.isAutoLocation({ name: "", latitude: null }), true);
assert.equal(HudModel.isAutoLocation({ name: "Tokyo", latitude: null }), false);

const meteo = HudModel.openMeteoCurrentCondition(
  JSON.stringify({ current: { temperature_2m: 18.6, weather_code: 0, is_day: 1 } })
);
assert.deepEqual(meteo, { tempC: "19", tempF: "65", icon: "" });
assert.equal(HudModel.openMeteoCurrentCondition("x".repeat(70000)), null);

const wttr = HudModel.wttrCurrentCondition(
  JSON.stringify({
    current_condition: [{ temp_C: "12", temp_F: "54", weatherCode: "119" }],
    nearest_area: [{ country: [{ value: "United States" }] }],
  })
);
assert.deepEqual(wttr, { tempC: "12", tempF: "54", icon: "", country: "United States" });
assert.equal(HudModel.shouldUseImperial("", "en_US.UTF-8", "CN"), false);
assert.equal(HudModel.shouldUseImperial("", "en_GB.UTF-8", "US"), true);
assert.equal(HudModel.formatTemp("19", "65", false), "19°C");
assert.equal(HudModel.formatTemp("19", "65", true), "65°F");

// ---- Built-in omarchy.clock & omarchy.weather alignment ----
const sampleLayout = {
  left: [{ id: "konochi.konospaces" }],
  right: [
    { id: "omarchy.clock", format: "HH:mm", verticalFormat: "HH\nmm" },
    { id: "omarchy.weather", unit: "metric" },
  ],
};
assert.equal(HudModel.findLayoutEntry(sampleLayout, "omarchy.clock").format, "HH:mm");
assert.equal(HudModel.findLayoutEntry(sampleLayout, "omarchy.missing"), null);

assert.deepEqual(
  HudModel.resolveClockFormats({}, sampleLayout),
  { format: "HH:mm", verticalFormat: "HH\nmm" }
);
assert.deepEqual(
  HudModel.resolveClockFormats({ dateFormat: "", verticalDateFormat: "" }, {}),
  { format: "dddd HH:mm", verticalFormat: "HH\n—\nmm" }
);
assert.deepEqual(
  HudModel.resolveClockFormats({ dateFormat: "yyyy-MM-dd HH:mm", verticalDateFormat: "dd\nMM" }, sampleLayout),
  { format: "yyyy-MM-dd HH:mm", verticalFormat: "dd\nMM" }
);

assert.equal(HudModel.clockNeedsSeconds("HH:mm"), false);
assert.equal(HudModel.clockNeedsSeconds("HH:mm:ss"), true);
assert.equal(HudModel.clockNeedsSeconds("'s' HH:mm"), false);
assert.equal(HudModel.isoWeekLiteral(2026, 11, 11), "50");
assert.equal(
  HudModel.expandIsoWeekFormat(new Date(2026, 11, 11, 10, 35), "d MMMM 'W'ww yyyy"),
  "d MMMM 'W'50 yyyy"
);

assert.equal(HudModel.resolveWeatherUnit({}, sampleLayout), "metric");
assert.equal(HudModel.resolveWeatherUnit({ weatherUnit: "imperial" }, sampleLayout), "imperial");
assert.equal(HudModel.resolveWeatherUnit({}, {}), "");

// ---- Tooltip escaping & QML structural checks ----
assert.equal(
  HudModel.safeTooltip('<img src="https://example.invalid/tracker"> & test'),
  '&lt;img src="https://example.invalid/tracker"&gt; &amp; test'
);

const widgetQml = fs.readFileSync(path.join(ROOT, "BarWidget.qml"), "utf8");
const overlayQml = fs.readFileSync(path.join(ROOT, "HudOverlay.qml"), "utf8");
const panelQml = fs.readFileSync(path.join(ROOT, "HudPanel.qml"), "utf8");

assert.ok(widgetQml.includes("HudModel.safeTooltip("));
assert.ok(!widgetQml.includes("!inTraySection"), "Must still work when placed inside bar.layout.tray");
assert.ok(overlayQml.includes("WlrLayer.Top"));
assert.ok(overlayQml.includes("WlrKeyboardFocus.None"));
assert.ok(overlayQml.includes("ExclusionMode.Ignore"));
assert.ok(overlayQml.includes("mask: Region {}"));
assert.ok(overlayQml.includes('WlrLayershell.namespace: "omarchy-bar"'));
assert.ok(overlayQml.includes("Style.duration("));
assert.ok(!overlayQml.includes("border.width"));
assert.ok(!overlayQml.includes("border.color"));
assert.ok(!overlayQml.includes("dividerRect"));
assert.ok(!overlayQml.includes("showDivider"));
assert.ok(overlayQml.includes("firstGuest"));
assert.ok(overlayQml.includes("workspaceModeGlyph"));
assert.ok(overlayQml.includes("(occupied || shown) ? 1.0 : 0.5"));
assert.ok(panelQml.includes("Commons.Color.popups.text"));
assert.ok(panelQml.includes("KeyboardPanel"));

for (const [name, content] of [["HudOverlay.qml", overlayQml], ["HudPanel.qml", panelQml]]) {
  const textBlocks = content.match(/\bText\s*\{[^}]*\}/g) || [];
  assert.ok(textBlocks.length > 0, `${name} should contain Text elements`);
  for (const block of textBlocks) {
    assert.ok(block.includes("textFormat: Text.PlainText"), `${name} Text missing Text.PlainText:\n${block}`);
  }
}

console.log("All Konohud model and structure tests passed.");
