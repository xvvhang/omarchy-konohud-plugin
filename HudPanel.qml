pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls as Controls
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "HudModel.js" as HudModel

Panel {
  id: root
  moduleName: "konochi.konohud"
  manageIpc: false

  property var hostWidget: null
  property var anchorItem: null

  readonly property string fontFamily: bar ? bar.fontFamily : Style.font.family
  readonly property color panelForeground: Commons.Color.popups.text
  readonly property color dimColor: Qt.darker(panelForeground, 1.45)
  readonly property color accentColor: Commons.Color.accent
  readonly property color urgentColor: bar ? bar.urgent : Commons.Color.urgent

  property int cursorIndex: 0

  Translations {
    id: strings
    directory: Qt.resolvedUrl("i18n")
  }

  onOpenedChanged: {
    if (opened) {
      contentScroll.contentY = 0
      cursorIndex = 0
    }
  }

  function itemGlyph(id) {
    if (id === "workspace") return "\u{f056e}"
    if (id === "date") return "\u{f00ed}"
    if (id === "weather") return "\ue30d"
    if (id === "nightlight") return "\u{f050e}"
    if (id === "silent") return "\u{f009b}"
    if (id === "caffeine") return "\u{ef59}"
    return "\u{f0e5a}"
  }

  function itemLabel(id) {
    return strings.t("item." + id + ".label")
  }

  function itemPreview(id) {
    if (!hostWidget) return ""
    if (id === "workspace") {
      var list = hostWidget.hudWorkspaces || []
      if (list.length === 0) return strings.t("state.none")
      var parts = []
      for (var i = 0; i < list.length; i++) parts.push(hostWidget.workspaceLabel(list[i]))
      return parts.join(" · ")
    }
    if (id === "date") return hostWidget.dateDisplayText || ""
    if (id === "weather") {
      if (hostWidget.weatherAvailable) {
        return (hostWidget.weatherIcon ? hostWidget.weatherIcon + " " : "") + (hostWidget.weatherTempText || "")
      }
      return hostWidget.weatherLoading ? strings.t("state.loading") : strings.t("state.none")
    }
    if (id === "nightlight") return hostWidget.nightlightActive ? strings.t("state.on") : strings.t("state.off")
    if (id === "silent") return hostWidget.silentActive ? strings.t("state.on") : strings.t("state.off")
    if (id === "caffeine") return hostWidget.caffeineActive ? strings.t("state.on") : strings.t("state.off")
    return ""
  }

  function moveCursorItem(delta) {
    if (!hostWidget) return
    var order = hostWidget.itemOrder || []
    if (cursorIndex < 0 || cursorIndex >= order.length) return
    var id = order[cursorIndex]
    var target = Math.max(0, Math.min(order.length - 1, cursorIndex + delta))
    if (target === cursorIndex) return
    if (hostWidget.moveItem(id, delta)) cursorIndex = target
  }

  KeyboardPanel {
    id: popup
    anchorItem: root.anchorItem
    bar: root.bar
    owner: root.hostWidget
    open: root.opened
    focusTarget: contentScroll
    contentWidth: fittedContentWidth(Style.space(350))
    contentHeight: fittedContentHeight(column.implicitHeight, Style.space(620))

    Item {
      id: panelBody
      anchors.fill: parent

      Flickable {
        id: contentScroll
        readonly property bool needsScroll: column.implicitHeight > height + 1

        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.rightMargin: needsScroll ? -Style.space(8) : 0
        clip: true
        contentWidth: width
        contentHeight: column.implicitHeight
        boundsBehavior: Flickable.StopAtBounds
        flickableDirection: Flickable.VerticalFlick
        interactive: needsScroll

        Controls.ScrollBar.vertical: Controls.ScrollBar {
          id: panelScrollBar
          anchors.top: parent.top
          anchors.bottom: parent.bottom
          anchors.right: parent.right
          width: Style.space(4)
          padding: 0
          policy: contentScroll.needsScroll ? Controls.ScrollBar.AlwaysOn : Controls.ScrollBar.AlwaysOff
          visible: contentScroll.needsScroll
          background: Item {}
          contentItem: Rectangle {
            implicitWidth: Style.space(4)
            radius: width / 2
            color: root.panelForeground
            opacity: panelScrollBar.pressed ? 0.65 : (panelScrollBar.hovered ? 0.45 : 0.25)
          }
        }

        Keys.onEscapePressed: root.close()
        Keys.onUpPressed: function(event) {
          var order = root.hostWidget ? root.hostWidget.itemOrder : []
          if (order.length === 0) return
          if (event.modifiers & (Qt.ShiftModifier | Qt.AltModifier)) {
            root.moveCursorItem(-1)
          } else {
            root.cursorIndex = (root.cursorIndex + order.length - 1) % order.length
          }
          event.accepted = true
        }
        Keys.onDownPressed: function(event) {
          var order = root.hostWidget ? root.hostWidget.itemOrder : []
          if (order.length === 0) return
          if (event.modifiers & (Qt.ShiftModifier | Qt.AltModifier)) {
            root.moveCursorItem(1)
          } else {
            root.cursorIndex = (root.cursorIndex + 1) % order.length
          }
          event.accepted = true
        }
        Keys.onSpacePressed: function(event) {
          var order = root.hostWidget ? root.hostWidget.itemOrder : []
          if (root.hostWidget && root.cursorIndex >= 0 && root.cursorIndex < order.length) {
            root.hostWidget.toggleItem(order[root.cursorIndex])
          }
          event.accepted = true
        }
        Keys.onReturnPressed: function(event) {
          var order = root.hostWidget ? root.hostWidget.itemOrder : []
          if (root.hostWidget && root.cursorIndex >= 0 && root.cursorIndex < order.length) {
            root.hostWidget.toggleItem(order[root.cursorIndex])
          }
          event.accepted = true
        }
        Keys.onEnterPressed: function(event) {
          var order = root.hostWidget ? root.hostWidget.itemOrder : []
          if (root.hostWidget && root.cursorIndex >= 0 && root.cursorIndex < order.length) {
            root.hostWidget.toggleItem(order[root.cursorIndex])
          }
          event.accepted = true
        }

        Column {
          id: column
          x: LayoutMirroring.enabled && contentScroll.needsScroll ? Style.space(8) : 0
          width: panelBody.width
          spacing: Style.space(12)

          PanelHero {
            width: parent.width
            title: strings.t("title")
            meta: strings.t("meta")
            foreground: root.panelForeground
            fontFamily: root.fontFamily
            iconComponent: Component {
              Item {
                width: Style.font.display
                height: width
                OpticalGlyph {
                  anchors.fill: parent
                  text: "\u{f0e5a}"
                  color: root.panelForeground
                  fontFamily: root.fontFamily
                  fontSize: Style.font.display
                }
              }
            }
          }

          Text {
            visible: !!(root.hostWidget && root.hostWidget.saveError !== "")
            width: parent.width
            textFormat: Text.PlainText
            text: root.hostWidget ? root.hostWidget.saveError : ""
            color: root.urgentColor
            font.family: root.fontFamily
            font.pixelSize: Style.font.caption
            wrapMode: Text.WordWrap
          }

          Toggle {
            width: parent.width
            label: strings.t("toggle.enabled.label")
            description: strings.t("toggle.enabled.desc")
            foreground: root.panelForeground
            accent: root.accentColor
            fontFamily: root.fontFamily
            checked: !!(root.hostWidget && root.hostWidget.hudEnabled)
            onClicked: if (root.hostWidget) root.hostWidget.toggleHudEnabled()
          }

          PanelSeparator {
            foreground: root.panelForeground
          }

          Item {
            width: parent.width
            implicitHeight: Math.max(modulesHeader.implicitHeight, modulesSummary.implicitHeight)

            PanelSectionHeader {
              id: modulesHeader
              anchors.left: parent.left
              anchors.verticalCenter: parent.verticalCenter
              text: strings.t("section.modules")
              foreground: root.panelForeground
              fontFamily: root.fontFamily
            }

            Text {
              id: modulesSummary
              anchors.right: parent.right
              anchors.verticalCenter: parent.verticalCenter
              textFormat: Text.PlainText
              text: strings.t("modules.summary")
                .arg(Commons.I18n.formatNumber(root.hostWidget ? root.hostWidget.orderedEnabled.length : 0))
                .arg(Commons.I18n.formatNumber(HudModel.ITEM_IDS.length))
              color: root.dimColor
              font.family: root.fontFamily
              font.pixelSize: Style.font.caption
            }
          }

          Column {
            width: parent.width
            spacing: Style.space(6)

            Repeater {
              id: moduleRepeater
              model: root.hostWidget ? root.hostWidget.itemOrder : []

              delegate: BorderSurface {
                id: itemRow
                required property string modelData
                required property int index

                readonly property bool isEnabled: !!(root.hostWidget && root.hostWidget.isItemEnabled(modelData))
                readonly property bool isFirst: index === 0
                readonly property bool isLast: index === (moduleRepeater.count - 1)
                readonly property bool hot: (root.cursorIndex === index) || rowMouse.containsMouse

                width: column.width
                implicitHeight: Math.max(Style.space(46), rowMeta.implicitHeight + Style.space(14))
                radius: Style.cornerRadius
                color: Style.controlFill(false, hot, root.panelForeground, root.accentColor)
                borderSpec: Border.controlSpec(hot ? "hover-cursor" : "normal", root.panelForeground, root.accentColor)

                Behavior on color { ColorAnimation { duration: Style.duration(100) } }

                MouseArea {
                  id: rowMouse
                  anchors.left: parent.left
                  anchors.right: controlsRow.left
                  anchors.top: parent.top
                  anchors.bottom: parent.bottom
                  anchors.rightMargin: Style.space(4)
                  hoverEnabled: true
                  cursorShape: Qt.PointingHandCursor
                  onEntered: root.cursorIndex = itemRow.index
                  onClicked: {
                    root.cursorIndex = itemRow.index
                    if (root.hostWidget) root.hostWidget.toggleItem(itemRow.modelData)
                  }
                }

                Item {
                  id: rowGlyphWrap
                  anchors.left: parent.left
                  anchors.leftMargin: Style.space(10)
                  anchors.verticalCenter: parent.verticalCenter
                  width: Style.space(22)
                  height: Style.space(22)
                  opacity: itemRow.isEnabled ? 1.0 : 0.45

                  OpticalGlyph {
                    anchors.centerIn: parent
                    width: Style.space(20)
                    height: Style.space(20)
                    text: root.itemGlyph(itemRow.modelData)
                    fontFamily: root.fontFamily
                    fontSize: Style.font.icon
                    paintedSize: Style.font.icon
                    color: root.panelForeground
                  }
                }

                Column {
                  id: rowMeta
                  anchors.left: rowGlyphWrap.right
                  anchors.leftMargin: Style.space(10)
                  anchors.right: controlsRow.left
                  anchors.rightMargin: Style.space(8)
                  anchors.verticalCenter: parent.verticalCenter
                  spacing: Style.space(1)

                  Text {
                    width: parent.width
                    textFormat: Text.PlainText
                    text: root.itemLabel(itemRow.modelData)
                    color: root.panelForeground
                    opacity: itemRow.isEnabled ? 1.0 : 0.65
                    font.family: root.fontFamily
                    font.pixelSize: Style.font.body
                    font.bold: true
                    elide: Text.ElideRight
                  }

                  Text {
                    width: parent.width
                    textFormat: Text.PlainText
                    text: root.itemPreview(itemRow.modelData)
                    color: root.dimColor
                    font.family: root.fontFamily
                    font.pixelSize: Style.font.caption
                    elide: Text.ElideRight
                  }
                }

                Row {
                  id: controlsRow
                  anchors.right: parent.right
                  anchors.rightMargin: Style.space(8)
                  anchors.verticalCenter: parent.verticalCenter
                  spacing: Style.space(4)

                  Button {
                    anchors.verticalCenter: parent.verticalCenter
                    iconText: "\uf077"
                    tooltipText: strings.t("action.moveUp")
                    foreground: root.panelForeground
                    accent: root.accentColor
                    bordered: true
                    enabled: !itemRow.isFirst
                    opacity: itemRow.isFirst ? 0.35 : 1.0
                    fontFamily: root.fontFamily
                    iconSize: Style.font.caption
                    horizontalPadding: Style.space(6)
                    verticalPadding: Style.space(4)
                    onClicked: {
                      if (itemRow.isFirst || !root.hostWidget) return
                      root.cursorIndex = Math.max(0, itemRow.index - 1)
                      root.hostWidget.moveItem(itemRow.modelData, -1)
                    }
                  }

                  Button {
                    anchors.verticalCenter: parent.verticalCenter
                    iconText: "\uf078"
                    tooltipText: strings.t("action.moveDown")
                    foreground: root.panelForeground
                    accent: root.accentColor
                    bordered: true
                    enabled: !itemRow.isLast
                    opacity: itemRow.isLast ? 0.35 : 1.0
                    fontFamily: root.fontFamily
                    iconSize: Style.font.caption
                    horizontalPadding: Style.space(6)
                    verticalPadding: Style.space(4)
                    onClicked: {
                      if (itemRow.isLast || !root.hostWidget) return
                      root.cursorIndex = itemRow.index + 1
                      root.hostWidget.moveItem(itemRow.modelData, 1)
                    }
                  }

                  ToggleSwitch {
                    anchors.verticalCenter: parent.verticalCenter
                    checked: itemRow.isEnabled
                    foreground: root.panelForeground
                    accent: root.accentColor
                    trackHeight: Math.max(18, Math.round(Style.spacing.controlHeight * 0.48))
                    onToggled: {
                      root.cursorIndex = itemRow.index
                      if (root.hostWidget) root.hostWidget.toggleItem(itemRow.modelData)
                    }
                  }
                }
              }
            }
          }

          Text {
            width: parent.width
            textFormat: Text.PlainText
            text: strings.t("footer.hint")
            color: root.dimColor
            font.family: root.fontFamily
            font.pixelSize: Style.font.caption
            wrapMode: Text.WordWrap
          }
        }
      }
    }
  }
}
