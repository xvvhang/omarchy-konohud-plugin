pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "HudModel.js" as HudModel

BarWidget {
  id: root
  moduleName: "konochi.konohud"

  readonly property string homeDir: Quickshell.env("HOME")
  readonly property string stateHome: Quickshell.env("XDG_STATE_HOME") || (homeDir + "/.local/state")
  readonly property string openMeteoUserAgent: "omarchy-shell (+https://github.com/omacom/omarchy)"

  // ---- Persistent settings ----
  readonly property bool hudEnabled: setting("enabled", true) !== false
  readonly property var itemOrder: HudModel.normalizeOrder(settings ? settings.order : null)
  readonly property var enabledItems: HudModel.normalizeEnabled(settings ? settings.items : undefined)
  readonly property var orderedEnabled: HudModel.orderedEnabledItems(itemOrder, enabledItems)
  readonly property var resolvedClockFormats: HudModel.resolveClockFormats(settings, bar ? bar.layoutConfig : null)
  readonly property string dateFormat: resolvedClockFormats.format
  readonly property string verticalDateFormat: resolvedClockFormats.verticalFormat
  readonly property string activeDateFormat: vertical ? verticalDateFormat : dateFormat
  readonly property bool clockShowsSeconds: HudModel.clockNeedsSeconds(activeDateFormat)
  readonly property string weatherUnit: HudModel.resolveWeatherUnit(settings, bar ? bar.layoutConfig : null)
  readonly property int weatherRefreshMinutes: Math.max(5, parseInt(setting("weatherRefreshMinutes", 15), 10) || 15)
  property string saveError: ""

  function isItemEnabled(id) {
    return enabledItems.indexOf(id) !== -1
  }

  function saveEntryPatch(patch) {
    if (!root.bar || !root.bar.shell || typeof root.bar.shell.updateEntryInline !== "function") {
      saveError = strings.t("error.save")
      return false
    }
    var next = Object.assign({}, root.settings || {}, patch, { id: root.moduleName })
    if (root.bar.shell.updateEntryInline(root.moduleName, next)) {
      root.settings = next
      saveError = ""
      return true
    }
    saveError = strings.t("error.save")
    return false
  }

  function toggleHudEnabled() {
    saveEntryPatch({ enabled: !hudEnabled })
  }

  function setItemEnabled(id, on) {
    var has = isItemEnabled(id)
    if (has === !!on) return true
    return saveEntryPatch({ items: HudModel.toggleItem(enabledItems, id) })
  }

  function toggleItem(id) {
    return saveEntryPatch({ items: HudModel.toggleItem(enabledItems, id) })
  }

  function moveItem(id, delta) {
    var nextOrder = HudModel.moveItem(itemOrder, id, delta)
    if (JSON.stringify(nextOrder) === JSON.stringify(itemOrder)) return true
    return saveEntryPatch({ order: nextOrder })
  }

  // ---- Display & panel visibility ----
  readonly property bool barHidden: !!(bar && bar.barHidden)
  readonly property bool sessionLocked: !!(bar && bar.sessionLocked)
  readonly property var hudScreen: {
    var window = root.QsWindow.window
    var candidate = window ? window.screen : null
    return candidate && candidate.name && candidate.name !== "FALLBACK"
      && candidate.width > 0 && candidate.height > 0 ? candidate : null
  }
  // Allow HUD even when Konohud is moved into bar.layout.tray.
  readonly property bool hudActive: hudEnabled && barHidden && !sessionLocked && hudScreen !== null
  readonly property bool needsLiveUpdates: hudActive || opened

  readonly property bool opened: panel.opened
  readonly property bool popoutSwitchClosing: panel.popoutSwitchClosing

  function open() { panel.open() }
  function close() { panel.close() }
  function closeForPopoutSwitch() { panel.closeForPopoutSwitch() }

  Translations {
    id: strings
    directory: Qt.resolvedUrl("i18n")
  }

  // ---- Workspace state (matching built-in omarchy.workspaces) ----
  readonly property var monitor: {
    var window = root.QsWindow.window
    return window && window.screen ? Hyprland.monitorFor(window.screen) : Hyprland.focusedMonitor
  }
  readonly property string monitorName: monitor ? monitor.name : ""
  property var monitors: []
  property var blocksPrimary: ({})
  property var blocksFallback: ({})
  readonly property var blocks: Object.keys(blocksPrimary).length > 0 ? blocksPrimary : blocksFallback
  readonly property var currentMonitor: monitors.find(function(m) { return m.name === root.monitorName }) || ({})
  readonly property int activeWorkspaceId: currentMonitor.activeWorkspace ? currentMonitor.activeWorkspace.id
    : (monitor && monitor.activeWorkspace ? monitor.activeWorkspace.id : 0)
  readonly property int block: blocks[monitorName] !== undefined ? blocks[monitorName]
    : (activeWorkspaceId > 0 ? HudModel.workspaceBlock(activeWorkspaceId) : 0)
  readonly property var workspaceSnapshot: Hyprland.workspaces.values.map(function(ws) {
    return { id: ws.id, name: ws.name, monitorName: ws.monitor ? ws.monitor.name : "", windows: ws.toplevels.values }
  })
  readonly property var hudWorkspaces: HudModel.buildWorkspaces(workspaceSnapshot, monitorName, block, activeWorkspaceId)

  property string activeMode: "dwindle"
  property var modeCache: ({})
  property int modeGeneration: 0
  property int modeProcWorkspace: -1
  property int modeProcGeneration: 0
  property bool modeStale: false
  readonly property string workspaceModeGlyph: HudModel.modeGlyph(activeMode)

  function workspaceLabel(entry) {
    if (!entry) return ""
    return entry.shown ? workspaceModeGlyph : String(entry.label || "")
  }

  function refreshWorkspaces() {
    if (!isItemEnabled("workspace")) return
    monitorRefresh.restart()
  }

  function showActiveMode() {
    if (!isItemEnabled("workspace") || activeWorkspaceId <= 0) return
    var cached = modeCache[activeWorkspaceId]
    if (cached !== undefined) activeMode = cached
    else readMode()
  }

  function readMode() {
    if (!isItemEnabled("workspace")) return
    if (modeProc.running) {
      modeStale = true
      return
    }
    var id = activeWorkspaceId
    if (id <= 0) return
    modeProcWorkspace = id
    modeProcGeneration = modeGeneration
    modeProc.command = ["omarchy-hyprland-workspace-layout-current", String(id)]
    modeProc.running = true
  }

  function refreshWorkspaceMode(clearCache) {
    if (!isItemEnabled("workspace")) return
    if (clearCache) {
      modeCache = ({})
      modeGeneration++
    }
    readMode()
  }

  FileView {
    path: root.stateHome + "/omarchy/monitors/workspaces"
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
    onLoaded: root.blocksPrimary = HudModel.parseMonitorBlocks(text())
    onLoadFailed: root.blocksPrimary = ({})
  }

  FileView {
    path: root.stateHome + "/omarchy/monitor-workspaces"
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
    onLoaded: root.blocksFallback = HudModel.parseMonitorBlocks(text())
    onLoadFailed: root.blocksFallback = ({})
  }

  FileView {
    path: root.stateHome + "/omarchy/workspace-layouts"
    watchChanges: true
    printErrors: false
    onFileChanged: if (root.isItemEnabled("workspace")) root.refreshWorkspaceMode(true)
  }

  FileView {
    path: root.activeWorkspaceId > 0 ? root.stateHome + "/omarchy/workspace-layouts/" + root.activeWorkspaceId + ".lua" : ""
    watchChanges: true
    printErrors: false
    onFileChanged: if (root.isItemEnabled("workspace")) root.refreshWorkspaceMode(true)
  }

  TimedProcess {
    id: modeProc
    timeoutMs: 4000
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        var mode = HudModel.normalizeWorkspaceMode(text)
        if (!mode || root.modeProcGeneration !== root.modeGeneration) return
        var next = Object.assign({}, root.modeCache)
        next[root.modeProcWorkspace] = mode
        root.modeCache = next
        if (root.modeProcWorkspace === root.activeWorkspaceId) root.activeMode = mode
      }
    }
    onExited: function() {
      if (!root.modeStale) return
      root.modeStale = false
      Qt.callLater(root.showActiveMode)
    }
  }

  Timer {
    id: monitorRefresh
    interval: 30
    onTriggered: {
      if (monitorQuery.running) monitorQuery.again = true
      else monitorQuery.running = true
    }
  }

  TimedProcess {
    id: monitorQuery
    timeoutMs: 4000
    property bool again: false
    command: ["hyprctl", "monitors", "-j"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        try {
          var parsed = JSON.parse(text)
          if (Array.isArray(parsed)) root.monitors = parsed
        } catch (e) {
          console.warn("Konohud: monitor query parse failed", e)
        }
      }
    }
    onExited: function() {
      if (again) {
        again = false
        monitorRefresh.restart()
      }
    }
  }

  Connections {
    target: Hyprland
    function onRawEvent(event) {
      if (!root.isItemEnabled("workspace")) return
      var name = event ? String(event.name) : ""
      if (name === "configreloaded") root.refreshWorkspaceMode(true)
      if (name.indexOf("activespecial") === 0 || name.indexOf("focusedmon") === 0 || name.indexOf("monitor") === 0
          || name === "workspacev2" || name === "moveworkspacev2" || name === "changeworkspaceid" || name === "configreloaded") {
        root.refreshWorkspaces()
        Hyprland.refreshMonitors()
        if (name === "moveworkspacev2" || name === "changeworkspaceid") Hyprland.refreshWorkspaces()
      }
    }
  }

  // ---- Date & Time ----
  property date currentDate: new Date()
  readonly property var formatLocale: Qt.locale(Commons.I18n.formatLocale)

  function formatClock(date, fmt) {
    var expanded = HudModel.expandIsoWeekFormat(date, fmt, Commons.I18n.formatNumber)
    return date.toLocaleString(formatLocale, expanded)
  }

  readonly property string dateDisplayText: formatClock(currentDate, dateFormat)
  readonly property var verticalDateLines: formatClock(currentDate, verticalDateFormat).split("\n")

  function syncClock() {
    currentDate = new Date()
    if (root.needsLiveUpdates && root.isItemEnabled("date")) {
      clockTimer.interval = HudModel.msUntilNextTick(Date.now(), root.clockShowsSeconds ? 1000 : 60000)
      clockTimer.restart()
    } else {
      clockTimer.stop()
    }
  }

  onClockShowsSecondsChanged: if (needsLiveUpdates && isItemEnabled("date")) syncClock()

  Timer {
    id: clockTimer
    repeat: false
    onTriggered: root.syncClock()
  }

  // ---- Weather ----
  property var configuredLocationState: ({ name: "", latitude: null, longitude: null, country: "" })
  property var detectedLocationState: ({ name: "", latitude: null, longitude: null, country: "" })
  property bool detectingLocation: false
  readonly property bool autoLocation: HudModel.isAutoLocation(configuredLocationState)
  readonly property var locationState: HudModel.effectiveLocation(configuredLocationState, detectedLocationState)
  readonly property string locationQuery: HudModel.wttrLocationQuery(locationState.name, locationState.latitude, locationState.longitude)

  property string weatherIcon: ""
  property string weatherTempC: ""
  property string weatherTempF: ""
  property string weatherCountry: ""
  property string weatherCountryQuery: ""
  property string openMeteoQuery: ""
  property string wttrRequestQuery: ""
  property bool weatherLoading: false

  readonly property string effectiveWeatherCountry: weatherCountryQuery === locationQuery ? weatherCountry : ""
  readonly property string unitLocale: String(Quickshell.env("LC_ALL") || Quickshell.env("LC_MEASUREMENT") || Quickshell.env("LANG") || Qt.locale().name || "")
  readonly property string unitCountry: String(locationState.country || effectiveWeatherCountry || "")
  readonly property bool useImperial: HudModel.shouldUseImperial(weatherUnit, unitLocale, unitCountry)
  readonly property string weatherTempText: HudModel.formatTemp(weatherTempC, weatherTempF, useImperial, Commons.I18n.formatNumber)
  readonly property bool weatherAvailable: weatherIcon !== "" || weatherTempText !== ""

  FileView {
    id: weatherLocationFile
    path: root.homeDir + "/.local/state/omarchy/settings/weather.json"
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
    onLoaded: root.configuredLocationState = HudModel.parseLocationFile(text())
    onLoadFailed: root.configuredLocationState = HudModel.parseLocationFile("")
  }

  Timer {
    id: weatherLocationGuard
    interval: 1500
    running: true
    repeat: false
    onTriggered: weatherLocationFile.reload()
  }

  onLocationQueryChanged: {
    if (weatherCountryQuery !== locationQuery) weatherCountry = ""
    if (openMeteoQuery !== locationQuery) openMeteoQuery = ""
    if (isItemEnabled("weather") && (hudEnabled || opened)) Qt.callLater(refreshWeather)
  }

  function refreshWeather() {
    if (!isItemEnabled("weather")) return
    var lat = parseFloat(String(locationState.latitude))
    var lon = parseFloat(String(locationState.longitude))
    if (!isNaN(lat) && !isNaN(lon)) {
      startOpenMeteoFetch(lat, lon)
      if (String(locationState.country || "") === "" && weatherCountryQuery !== locationQuery) {
        startWttrFetch(locationQuery)
      }
      return
    }
    if (autoLocation) {
      if (!geoProc.running) {
        detectingLocation = true
        weatherLoading = true
        geoProc.running = true
      }
      return
    }
    var query = locationQuery
    if (query !== "") startWttrFetch(query)
  }

  function startOpenMeteoFetch(lat, lon) {
    if (openMeteoProc.running) return
    weatherLoading = true
    var url = "https://api.open-meteo.com/v1/forecast"
      + "?latitude=" + encodeURIComponent(String(lat))
      + "&longitude=" + encodeURIComponent(String(lon))
      + "&current=temperature_2m,weather_code,is_day"
      + "&timezone=auto"
    openMeteoProc.command = ["curl", "-fsS", "--max-time", "6", "--max-filesize", "65536", "-A", root.openMeteoUserAgent, url]
    openMeteoProc.running = true
  }

  function startWttrFetch(query) {
    if (wttrProc.running || !query && !autoLocation) return
    weatherLoading = true
    wttrRequestQuery = String(query || "")
    wttrProc.command = ["curl", "-fsS", "--max-time", "6", "--max-filesize", "262144", "https://wttr.in/" + wttrRequestQuery + "?format=j1"]
    wttrProc.running = true
  }

  TimedProcess {
    id: geoProc
    timeoutMs: 7000
    command: ["curl", "-fsS", "--max-time", "4", "--max-filesize", "65536", "https://geo.omarchy.org/"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        var detected = HudModel.parseLocationFile(text)
        var q = HudModel.wttrLocationQuery(detected.name, detected.latitude, detected.longitude)
        if (q !== "") root.detectedLocationState = detected
      }
    }
    onExited: function() {
      root.detectingLocation = false
      var lat = parseFloat(String(root.locationState.latitude))
      var lon = parseFloat(String(root.locationState.longitude))
      if (!isNaN(lat) && !isNaN(lon)) {
        root.startOpenMeteoFetch(lat, lon)
        if (String(root.locationState.country || "") === "" && root.weatherCountryQuery !== root.locationQuery) {
          root.startWttrFetch(root.locationQuery)
        }
      } else {
        root.startWttrFetch(root.locationQuery)
      }
    }
  }

  TimedProcess {
    id: openMeteoProc
    timeoutMs: 8000
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        var parsed = HudModel.openMeteoCurrentCondition(text)
        if (parsed) {
          root.weatherIcon = parsed.icon
          root.weatherTempC = parsed.tempC
          root.weatherTempF = parsed.tempF
          root.openMeteoQuery = root.locationQuery
        }
      }
    }
    onExited: root.weatherLoading = false
  }

  TimedProcess {
    id: wttrProc
    timeoutMs: 8000
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        var parsed = HudModel.wttrCurrentCondition(text)
        if (parsed && root.wttrRequestQuery === root.locationQuery) {
          if (parsed.country) {
            root.weatherCountry = parsed.country
            root.weatherCountryQuery = root.wttrRequestQuery
          }
          if (root.openMeteoQuery !== root.locationQuery) {
            root.weatherIcon = parsed.icon
            root.weatherTempC = parsed.tempC
            root.weatherTempF = parsed.tempF
          }
        }
      }
    }
    onExited: root.weatherLoading = false
  }

  Timer {
    id: weatherTimer
    interval: root.weatherRefreshMinutes * 60000
    repeat: true
    running: root.isItemEnabled("weather") && (root.hudEnabled || root.opened)
    onTriggered: root.refreshWeather()
  }

  // ---- Indicators: Nightlight, Silent Mode, Caffeine ----
  property bool nightlightActive: false
  property bool silentActive: false
  property bool caffeineActive: false

  function refreshNightlight() {
    if (!isItemEnabled("nightlight")) return
    if (!nightlightProc.running) nightlightProc.running = true
  }

  TimedProcess {
    id: nightlightProc
    timeoutMs: 3000
    command: ["hyprctl", "hyprsunset", "temperature"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.nightlightActive = HudModel.isNightlightFromOutput(text)
    }
    onExited: function(code) {
      if (code !== 0) root.nightlightActive = false
    }
  }

  FileView {
    id: quietFile
    path: root.homeDir + "/.local/state/omarchy/notifications/quiet.json"
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
    onLoaded: root.silentActive = HudModel.parseQuietJson(text())
    onLoadFailed: root.silentActive = false
  }

  FileView {
    id: quietDirWatcher
    path: root.homeDir + "/.local/state/omarchy/notifications"
    watchChanges: true
    printErrors: false
    onFileChanged: quietFile.reload()
  }

  function refreshSilent() {
    if (!isItemEnabled("silent")) return
    quietFile.reload()
  }

  FileView {
    id: stayAwakeDirWatcher
    path: root.homeDir + "/.local/state/omarchy/indicators"
    watchChanges: true
    printErrors: false
    onFileChanged: root.refreshCaffeine()
  }

  function refreshCaffeine() {
    if (!isItemEnabled("caffeine")) return
    if (!caffeineProc.running) caffeineProc.running = true
  }

  TimedProcess {
    id: caffeineProc
    timeoutMs: 3000
    command: ["test", "-f", root.homeDir + "/.local/state/omarchy/indicators/stay-awake"]
    onExited: function(code) {
      root.caffeineActive = (code === 0)
    }
  }

  Timer {
    id: activePollTimer
    interval: 2000
    repeat: true
    running: root.needsLiveUpdates && (root.isItemEnabled("nightlight") || root.isItemEnabled("silent") || root.isItemEnabled("caffeine"))
    onTriggered: {
      root.refreshNightlight()
      root.refreshSilent()
      root.refreshCaffeine()
    }
  }

  // ---- Visible HUD list ----
  function isItemVisibleInHud(id) {
    if (id === "workspace") return hudWorkspaces.length > 0
    if (id === "date") return true
    if (id === "weather") return weatherAvailable
    if (id === "nightlight") return nightlightActive
    if (id === "silent") return silentActive
    if (id === "caffeine") return caffeineActive
    return false
  }

  readonly property var visibleHudItems: {
    var list = []
    for (var i = 0; i < orderedEnabled.length; i++) {
      var id = orderedEnabled[i]
      if (isItemVisibleInHud(id)) list.push(id)
    }
    return list
  }

  readonly property bool hudVisible: hudActive && visibleHudItems.length > 0

  function refreshAll() {
    if (isItemEnabled("workspace")) {
      refreshWorkspaces()
      refreshWorkspaceMode(true)
    }
    if (isItemEnabled("date")) syncClock()
    if (isItemEnabled("weather")) refreshWeather()
    if (isItemEnabled("nightlight")) refreshNightlight()
    if (isItemEnabled("silent")) refreshSilent()
    if (isItemEnabled("caffeine")) refreshCaffeine()
  }

  onNeedsLiveUpdatesChanged: {
    if (needsLiveUpdates) {
      if (isItemEnabled("date")) syncClock()
      if (isItemEnabled("nightlight")) refreshNightlight()
      if (isItemEnabled("silent")) refreshSilent()
      if (isItemEnabled("caffeine")) refreshCaffeine()
      if (isItemEnabled("workspace")) {
        refreshWorkspaces()
        refreshWorkspaceMode(true)
      }
    } else {
      clockTimer.stop()
    }
  }

  onEnabledItemsChanged: {
    if (!isItemEnabled("weather")) {
      geoProc.running = false
      openMeteoProc.running = false
      wttrProc.running = false
      weatherLoading = false
    } else if (hudEnabled || opened) {
      refreshWeather()
    }
    if (needsLiveUpdates) refreshAll()
  }

  onActiveWorkspaceIdChanged: if (isItemEnabled("workspace")) showActiveMode()
  onMonitorNameChanged: if (isItemEnabled("workspace")) {
    Qt.callLater(refreshWorkspaces)
    showActiveMode()
  }

  Component.onCompleted: {
    if (isItemEnabled("workspace")) {
      refreshWorkspaces()
      refreshWorkspaceMode(true)
    }
    if (isItemEnabled("date")) syncClock()
    if (isItemEnabled("weather") && hudEnabled) refreshWeather()
    if (isItemEnabled("nightlight")) refreshNightlight()
    if (isItemEnabled("silent")) refreshSilent()
    if (isItemEnabled("caffeine")) refreshCaffeine()
  }

  // ---- IPC ----
  ShellIpc {
    target: "konochi.konohud"

    function status(): string {
      return JSON.stringify({
        hudEnabled: root.hudEnabled,
        barHidden: root.barHidden,
        hudActive: root.hudActive,
        hudVisible: root.hudVisible,
        panelOpen: root.opened,
        order: root.itemOrder,
        enabledItems: root.enabledItems,
        orderedEnabled: root.orderedEnabled,
        visibleHudItems: root.visibleHudItems,
        workspaceCount: root.hudWorkspaces.length,
        activeMode: root.activeMode,
        workspaceModeGlyph: root.workspaceModeGlyph,
        dateText: root.dateDisplayText,
        weather: { icon: root.weatherIcon, temp: root.weatherTempText, available: root.weatherAvailable },
        nightlight: root.nightlightActive,
        silent: root.silentActive,
        caffeine: root.caffeineActive
      })
    }

    function open(): void { root.open() }
    function close(): void { root.close() }
    function toggle(): void { panel.toggle() }
    function toggleHud(): void { root.toggleHudEnabled() }
    function refresh(): void { root.broadcast("refreshAll") }
  }

  // ---- Bar button + Config panel + Floating HUD ----
  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  BarIconButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: "\u{f0e5a}"
    dimmed: !root.hudEnabled
    tooltipText: HudModel.safeTooltip(strings.t("tooltip.format").arg(
      root.hudEnabled
        ? strings.t("tooltip.on").arg(Commons.I18n.formatNumber(root.orderedEnabled.length)).arg(Commons.I18n.formatNumber(HudModel.ITEM_IDS.length))
        : strings.t("tooltip.off")
    ))
    onPressed: function(mouseButton) {
      if (mouseButton === Qt.RightButton) root.toggleHudEnabled()
      else panel.toggle()
    }
  }

  HudPanel {
    id: panel
    bar: root.bar
    settings: root.settings
    anchorItem: button
    hostWidget: root
  }

  Variants {
    model: root.hudVisible ? [root.hudScreen] : []
    delegate: Component {
      HudOverlay {
        required property var modelData
        hostWidget: root
        screen: modelData
      }
    }
  }
}
