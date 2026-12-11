// Pure HUD policy, ordering, formatting, and state parsing helpers.
// Shared by BarWidget.qml, HudOverlay.qml, HudPanel.qml, and Node unit tests.

var ITEM_IDS = ["workspace", "date", "weather", "nightlight", "silent", "caffeine"]
var INDICATOR_IDS = ["nightlight", "silent", "caffeine"]
var DEFAULT_ENABLED = ["workspace", "date", "weather", "nightlight", "silent", "caffeine"]

function isValidItemId(id) {
  return ITEM_IDS.indexOf(String(id || "")) !== -1
}

function isIndicatorItem(id) {
  return INDICATOR_IDS.indexOf(String(id || "")) !== -1
}

function normalizeOrder(order) {
  var result = []
  var source = Array.isArray(order) ? order : []
  for (var i = 0; i < source.length; i++) {
    var id = String(source[i] || "")
    if (isValidItemId(id) && result.indexOf(id) === -1) result.push(id)
  }
  for (var j = 0; j < ITEM_IDS.length; j++) {
    var fallback = ITEM_IDS[j]
    if (result.indexOf(fallback) === -1) result.push(fallback)
  }
  return result
}

function normalizeEnabled(items) {
  if (!Array.isArray(items)) return DEFAULT_ENABLED.slice()
  var result = []
  for (var i = 0; i < items.length; i++) {
    var id = String(items[i] || "")
    if (isValidItemId(id) && result.indexOf(id) === -1) result.push(id)
  }
  return result
}

function orderedEnabledItems(order, items) {
  var normalizedOrder = normalizeOrder(order)
  var normalizedEnabled = normalizeEnabled(items)
  var result = []
  for (var i = 0; i < normalizedOrder.length; i++) {
    var id = normalizedOrder[i]
    if (normalizedEnabled.indexOf(id) !== -1) result.push(id)
  }
  return result
}

function toggleItem(items, id) {
  var key = String(id || "")
  var list = normalizeEnabled(items)
  if (!isValidItemId(key)) return list
  var index = list.indexOf(key)
  if (index === -1) list.push(key)
  else list.splice(index, 1)
  return list
}

function moveItem(order, id, delta) {
  var key = String(id || "")
  var list = normalizeOrder(order)
  var index = list.indexOf(key)
  if (index === -1) return list
  var step = Number(delta) < 0 ? -1 : (Number(delta) > 0 ? 1 : 0)
  if (step === 0) return list
  var target = Math.max(0, Math.min(list.length - 1, index + step))
  if (target === index) return list
  var moved = list.splice(index, 1)[0]
  list.splice(target, 0, moved)
  return list
}

// ---- Workspace policy (simple numbers + overlays) ----

function workspaceKind(name) {
  var s = String(name || "")
  if (s === "special:minimized") return "minimized"
  if (s === "special:screensaver") return "internal"
  if (s.indexOf("special:") === 0) return "overlay"
  return "regular"
}

function workspaceSlot(id) {
  return (Number(id) - 1) % 10 + 1
}

function workspaceBlock(id) {
  return Math.floor((Number(id) - 1) / 10)
}

function isWorkspaceViewed(workspace, activeId, activeSpecial) {
  if (!workspace) return false
  var type = workspaceKind(workspace.name)
  if (type === "regular") return !activeSpecial && workspace.id === activeId
  return type === "overlay" && workspace.name === activeSpecial
}

function workspaceIcon(name) {
  if (name === "special:scratchpad") return "\u{f014c}"
  if (name === "special:qconsole") return "\uf489"
  if (workspaceKind(name) === "overlay") return "\u{f10ac}"
  return ""
}

function workspaceLabel(workspace, localBlock) {
  if (!workspace) return ""
  if (workspace.name === "special:scratchpad") return "S"
  if (workspace.name === "special:qconsole") return ">_"
  if (workspaceKind(workspace.name) === "overlay") return String(workspace.name).slice(8)
  if (workspace.id > 0 && /^\d+$/.test(String(workspace.name)) && workspaceBlock(workspace.id) === localBlock) {
    var slot = workspaceSlot(workspace.id)
    return slot === 10 ? "0" : String(slot)
  }
  return String(workspace.name || workspace.id)
}

function partitionWorkspaces(workspaces, monitorName, localBlock, activeId, monitors) {
  var regular = []
  var overlays = []
  var list = Array.isArray(workspaces) ? workspaces : []
  var monList = Array.isArray(monitors) ? monitors : []
  for (var i = 0; i < list.length; i++) {
    var ws = list[i]
    if (!ws) continue
    var type = workspaceKind(ws.name)
    var occupied = (ws.windows || []).length > 0
    if (type === "regular") {
      var local = ws.monitorName ? ws.monitorName === monitorName
        : (ws.id > 0 && workspaceBlock(ws.id) === localBlock)
      if ((local && occupied) || ws.id === activeId) regular.push(ws)
    } else if (type === "overlay") {
      var openHere = false
      var openElsewhere = false
      for (var j = 0; j < monList.length; j++) {
        var m = monList[j]
        if (m && m.specialWorkspace && m.specialWorkspace.name === ws.name) {
          if (m.name === monitorName) openHere = true
          else openElsewhere = true
        }
      }
      if (openHere || (occupied && !openElsewhere)) overlays.push(ws)
    }
  }
  regular.sort(function(a, b) {
    if ((a.id > 0) !== (b.id > 0)) return a.id > 0 ? -1 : 1
    return a.id > 0 ? a.id - b.id : String(a.name).localeCompare(String(b.name))
  })
  function priority(ws) { return ws.name === "special:scratchpad" ? 0 : ws.name === "special:qconsole" ? 1 : 2 }
  overlays.sort(function(a, b) { return priority(a) - priority(b) || String(a.name).localeCompare(String(b.name)) })
  return { regular: regular, overlays: overlays }
}

function parseMonitorBlocks(text) {
  var next = {}
  var rows = String(text || "").split("\n")
  for (var i = 0; i < rows.length; i++) {
    var fields = rows[i].split("\t")
    if (fields.length >= 3 && fields[1]) {
      var parsed = parseInt(fields[0], 10)
      if (!isNaN(parsed)) next[fields[1]] = parsed
    }
  }
  return next
}

// ---- Indicator state parsers ----

function parseNightlightTemperature(output) {
  var match = String(output || "").match(/([0-9]+)/)
  if (!match) return null
  var value = parseInt(match[1], 10)
  return isNaN(value) ? null : value
}

function isNightlightFromOutput(output) {
  var temp = parseNightlightTemperature(output)
  return temp !== null && temp < 6000
}

function parseQuietJson(raw) {
  var text = String(raw || "")
  if (!text.trim() || text.length > 65536) return false
  try {
    var parsed = JSON.parse(text)
    if (!parsed || typeof parsed !== "object" || Array.isArray(parsed)) return false
    return parsed.dnd === true
  } catch (e) {
    return false
  }
}

// ---- Weather helpers (compatible with Omarchy weather.json / Open-Meteo / wttr.in) ----

function countryCode(value) {
  var code = String(value || "").replace(/^\s+|\s+$/g, "").toUpperCase()
  return /^[A-Z]{2}$/.test(code) ? code : ""
}

function parseLocationFile(raw) {
  var unset = { name: "", latitude: null, longitude: null, country: "" }
  var text = String(raw || "")
  if (!text.trim() || text.length > 65536) return unset
  try {
    var data = JSON.parse(text)
    if (!data || typeof data !== "object" || Array.isArray(data)) return unset
    var latitude = parseFloat(data.latitude)
    var longitude = parseFloat(data.longitude)
    var hasCoordinates = !isNaN(latitude) && !isNaN(longitude) && Math.abs(latitude) <= 90 && Math.abs(longitude) <= 180
    return {
      name: typeof data.name === "string" ? data.name.replace(/^\s+|\s+$/g, "").slice(0, 128) : "",
      latitude: hasCoordinates ? latitude : null,
      longitude: hasCoordinates ? longitude : null,
      country: countryCode(data.country)
    }
  } catch (e) {
    return unset
  }
}

function isAutoLocation(state) {
  var s = state || {}
  return String(s.name || "") === "" && (s.latitude === null || s.latitude === undefined)
}

function effectiveLocation(configured, detected) {
  return isAutoLocation(configured) && detected ? detected : (configured || { name: "", latitude: null, longitude: null, country: "" })
}

function wttrLocationQuery(location, latitude, longitude) {
  var lat = parseFloat(String(latitude))
  var lon = parseFloat(String(longitude))
  if (!isNaN(lat) && !isNaN(lon)) return lat + "," + lon
  var name = String(location || "").replace(/^\s+|\s+$/g, "")
  return name === "" ? "" : encodeURIComponent(name)
}

function roundedTemp(value) {
  if (value === undefined || value === null || value === "") return ""
  var n = parseFloat(String(value))
  return isNaN(n) ? "" : String(Math.round(n))
}

function celsiusToFahrenheit(value) {
  if (value === undefined || value === null || value === "") return ""
  var n = parseFloat(String(value))
  return isNaN(n) ? "" : (n * 9 / 5) + 32
}

function iconForCode(code, night) {
  var c = parseInt(String(code || "0"), 10)
  switch (c) {
    case 113: return night ? "" : ""
    case 116: return night ? "" : ""
    case 119: case 122: return ""
    case 143: case 248: case 260: return night ? "\ue346" : "\ue313"
    case 176: case 263: case 353: return night ? "" : ""
    case 179: case 227: case 230: case 323: case 326: case 368: return night ? "" : ""
    case 182: case 185: case 281: case 284: case 311: case 314:
    case 317: case 320: case 350: case 362: case 365: case 374: case 377: return ""
    case 200: case 386: case 389: case 392: case 395: return ""
    case 266: case 293: case 296: case 299: case 302: case 305: case 308: case 356: case 359: return ""
    case 329: case 332: case 335: case 338: case 371: return ""
    default: return ""
  }
}

function iconForOpenMeteoCode(code, night) {
  var c = parseInt(String(code || "0"), 10)
  if (c === 0) return iconForCode(113, night)
  if (c === 1 || c === 2) return iconForCode(116, night)
  if (c === 3) return iconForCode(119, night)
  if (c === 45 || c === 48) return iconForCode(143, night)
  if (c === 51 || c === 53 || c === 55 || c === 56 || c === 57 || c === 61) return iconForCode(266, night)
  if (c === 63 || c === 65 || c === 66 || c === 67 || c === 80 || c === 81 || c === 82) return iconForCode(308, night)
  if (c === 71 || c === 73 || c === 75 || c === 77 || c === 85 || c === 86) return iconForCode(338, night)
  if (c === 95 || c === 96 || c === 99) return iconForCode(389, night)
  return iconForCode(119, night)
}

function openMeteoCurrentCondition(rawOrObj) {
  var data = rawOrObj
  if (typeof rawOrObj === "string") {
    if (!rawOrObj.trim() || rawOrObj.length > 65536) return null
    try { data = JSON.parse(rawOrObj) } catch (e) { return null }
  }
  var current = data && typeof data === "object" && !Array.isArray(data) ? data.current : null
  if (!current || current.temperature_2m === undefined || current.temperature_2m === null) return null
  var tempC = roundedTemp(current.temperature_2m)
  var tempF = roundedTemp(celsiusToFahrenheit(current.temperature_2m))
  if (tempC === "" && tempF === "") return null
  var icon = current.weather_code !== undefined && current.weather_code !== null
    ? iconForOpenMeteoCode(current.weather_code, Number(current.is_day) === 0)
    : ""
  return { tempC: tempC, tempF: tempF, icon: icon }
}

function wttrCurrentCondition(rawOrObj) {
  var data = rawOrObj
  if (typeof rawOrObj === "string") {
    if (!rawOrObj.trim() || rawOrObj.length > 262144) return null
    try { data = JSON.parse(rawOrObj) } catch (e) { return null }
  }
  if (!data || typeof data !== "object" || Array.isArray(data)) return null
  var list = Array.isArray(data.current_condition) ? data.current_condition : null
  var current = list && list[0] ? list[0] : null
  if (!current) return null
  var tempC = roundedTemp(current.temp_C)
  var tempF = roundedTemp(current.temp_F !== undefined && current.temp_F !== null ? current.temp_F : celsiusToFahrenheit(current.temp_C))
  if (tempC === "" && tempF === "") return null
  var icon = current.weatherCode !== undefined && current.weatherCode !== null ? iconForCode(current.weatherCode, false) : ""
  var area = Array.isArray(data.nearest_area) && data.nearest_area[0] ? data.nearest_area[0] : null
  var country = area && Array.isArray(area.country) && area.country[0] ? String(area.country[0].value || "") : ""
  return { tempC: tempC, tempF: tempF, icon: icon, country: country }
}

function localeUsesImperial(localeName) {
  var name = String(localeName || "").replace(".", "_")
  return /^[a-z]{2,3}[_-](US|LR|MM)($|[_.-])/i.test(name) || /^my($|[_.-])/i.test(name)
}

function countryUsesImperial(countryName) {
  var country = String(countryName || "")
    .replace(/^\s+|\s+$/g, "")
    .replace(/[._-]+/g, " ")
    .toLowerCase()
  if (!country) return null
  if (country === "us" || country === "usa" || country === "united states" || country === "united states of america") return true
  if (country === "liberia" || country === "lr" || country === "myanmar" || country === "mm" || country === "burma") return true
  return false
}

function shouldUseImperial(unitOverride, localeName, countryName) {
  var unit = String(unitOverride || "").replace(/^\s+|\s+$/g, "").toLowerCase()
  if (unit === "imperial") return true
  if (unit === "metric") return false
  var countryPreference = countryUsesImperial(countryName)
  if (countryPreference !== null) return countryPreference
  return localeUsesImperial(localeName)
}

function formatTemp(tempC, tempF, useImperial, fmt) {
  var raw = useImperial ? tempF : tempC
  if (raw === undefined || raw === null || raw === "") return ""
  var formatter = typeof fmt === "function" ? fmt : function(v) { return String(v) }
  return formatter(raw) + "°" + (useImperial ? "F" : "C")
}

// ---- Clock & layout alignment helpers ----

var LAYOUT_REGIONS = ["left", "centerBegin", "center", "centerEnd", "right", "tray"]

function findLayoutEntry(layoutConfig, targetId) {
  if (!layoutConfig || typeof layoutConfig !== "object") return null
  var want = String(targetId || "")
  if (!want) return null
  for (var r = 0; r < LAYOUT_REGIONS.length; r++) {
    var list = layoutConfig[LAYOUT_REGIONS[r]]
    if (!Array.isArray(list)) continue
    for (var i = 0; i < list.length; i++) {
      var entry = list[i]
      if (entry && typeof entry === "object" && String(entry.id || "") === want) return entry
    }
  }
  return null
}

function resolveClockFormats(hudSettings, layoutConfig) {
  var clockEntry = findLayoutEntry(layoutConfig, "omarchy.clock")
  var hudFormat = hudSettings && typeof hudSettings.dateFormat === "string" ? hudSettings.dateFormat : ""
  var hudVertical = hudSettings && typeof hudSettings.verticalDateFormat === "string" ? hudSettings.verticalDateFormat : ""
  var clockFormat = clockEntry && typeof clockEntry.format === "string" ? clockEntry.format : ""
  var clockVertical = clockEntry && typeof clockEntry.verticalFormat === "string" ? clockEntry.verticalFormat : ""
  return {
    format: hudFormat !== "" ? hudFormat : (clockFormat !== "" ? clockFormat : "dddd HH:mm"),
    verticalFormat: hudVertical !== "" ? hudVertical : (clockVertical !== "" ? clockVertical : "HH\n—\nmm")
  }
}

function resolveWeatherUnit(hudSettings, layoutConfig) {
  var hudUnit = hudSettings && typeof hudSettings.weatherUnit === "string"
    ? hudSettings.weatherUnit.replace(/^\s+|\s+$/g, "") : ""
  if (hudUnit !== "") return hudUnit
  var weatherEntry = findLayoutEntry(layoutConfig, "omarchy.weather")
  var entryUnit = weatherEntry && typeof weatherEntry.unit === "string"
    ? weatherEntry.unit.replace(/^\s+|\s+$/g, "") : ""
  return entryUnit
}

function clockNeedsSeconds(format) {
  var text = String(format === undefined || format === null ? "" : format)
  return /s/.test(text.replace(/'[^']*'?/g, ""))
}

function pad2(value) {
  var n = Number(value)
  return (n < 10 ? "0" : "") + n
}

function isoWeek(year, month, day) {
  var date = new Date(Date.UTC(year, month, day))
  var weekday = date.getUTCDay() || 7
  date.setUTCDate(date.getUTCDate() + 4 - weekday)
  var yearStart = new Date(Date.UTC(date.getUTCFullYear(), 0, 1))
  return Math.ceil(((date.getTime() - yearStart.getTime()) / 86400000 + 1) / 7)
}

function isoWeekLiteral(year, month, day) {
  return pad2(isoWeek(year, month, day))
}

function expandIsoWeekFormat(date, format, numberFormatter) {
  var fmt = String(format === undefined || format === null ? "" : format)
  if (!date || fmt.indexOf("ww") === -1) return fmt
  var week = isoWeekLiteral(date.getFullYear(), date.getMonth(), date.getDate())
  var formatter = typeof numberFormatter === "function" ? numberFormatter : function(v) { return String(v) }
  var localized = week.split("").map(function(digit) { return formatter(digit) }).join("")
  return fmt.replace(/ww/g, localized)
}

function msUntilNextTick(nowMs, stepMs) {
  var step = Math.max(100, Number(stepMs) || 60000)
  var rem = step - (Number(nowMs) % step)
  return rem <= 0 ? step : rem
}

function safeTooltip(value) {
  return String(value || "").replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;")
}

if (typeof module !== "undefined") {
  module.exports = {
    ITEM_IDS: ITEM_IDS,
    INDICATOR_IDS: INDICATOR_IDS,
    DEFAULT_ENABLED: DEFAULT_ENABLED,
    isValidItemId: isValidItemId,
    isIndicatorItem: isIndicatorItem,
    normalizeOrder: normalizeOrder,
    normalizeEnabled: normalizeEnabled,
    orderedEnabledItems: orderedEnabledItems,
    toggleItem: toggleItem,
    moveItem: moveItem,
    workspaceKind: workspaceKind,
    workspaceSlot: workspaceSlot,
    workspaceBlock: workspaceBlock,
    isWorkspaceViewed: isWorkspaceViewed,
    workspaceIcon: workspaceIcon,
    workspaceLabel: workspaceLabel,
    partitionWorkspaces: partitionWorkspaces,
    parseMonitorBlocks: parseMonitorBlocks,
    parseNightlightTemperature: parseNightlightTemperature,
    isNightlightFromOutput: isNightlightFromOutput,
    parseQuietJson: parseQuietJson,
    countryCode: countryCode,
    parseLocationFile: parseLocationFile,
    isAutoLocation: isAutoLocation,
    effectiveLocation: effectiveLocation,
    wttrLocationQuery: wttrLocationQuery,
    roundedTemp: roundedTemp,
    celsiusToFahrenheit: celsiusToFahrenheit,
    iconForCode: iconForCode,
    iconForOpenMeteoCode: iconForOpenMeteoCode,
    openMeteoCurrentCondition: openMeteoCurrentCondition,
    wttrCurrentCondition: wttrCurrentCondition,
    localeUsesImperial: localeUsesImperial,
    countryUsesImperial: countryUsesImperial,
    shouldUseImperial: shouldUseImperial,
    formatTemp: formatTemp,
    findLayoutEntry: findLayoutEntry,
    resolveClockFormats: resolveClockFormats,
    resolveWeatherUnit: resolveWeatherUnit,
    clockNeedsSeconds: clockNeedsSeconds,
    isoWeek: isoWeek,
    isoWeekLiteral: isoWeekLiteral,
    expandIsoWeekFormat: expandIsoWeekFormat,
    msUntilNextTick: msUntilNextTick,
    safeTooltip: safeTooltip
  }
}
