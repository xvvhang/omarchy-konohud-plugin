pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "HudModel.js" as HudModel

PanelWindow {
  id: hud

  required property var hostWidget

  readonly property string barPosition: hostWidget.bar && hostWidget.bar.position ? hostWidget.bar.position : "top"
  readonly property bool vertical: barPosition === "left" || barPosition === "right"
  readonly property var visibleItems: hostWidget.visibleHudItems
  readonly property var workspaces: hostWidget.hudWorkspaces
  readonly property var barConfig: hostWidget.bar && hostWidget.bar.shell && hostWidget.bar.shell.barConfig
    ? hostWidget.bar.shell.barConfig : ({})
  readonly property string barLook: {
    var look = barConfig.background
    if (look === "opaque" || look === "glassy" || look === "none") return look
    if (barConfig.transparent === true || (hostWidget.bar && hostWidget.bar.transparent)) return "none"
    return "opaque"
  }
  readonly property bool barTransparent: barLook === "none" || !!(hostWidget.bar && hostWidget.bar.transparent)
  readonly property bool barGlassy: !barTransparent && barLook === "glassy"
  readonly property color baseBackground: hostWidget.bar ? hostWidget.bar.background : Commons.Color.bar.background
  readonly property color glassBackground: Qt.rgba(baseBackground.r, baseBackground.g, baseBackground.b, Math.min(baseBackground.a, 0.35))
  readonly property color pillBackground: barTransparent ? "transparent" : (barGlassy ? glassBackground : baseBackground)
  readonly property string fontFamily: hostWidget.bar && hostWidget.bar.fontFamily ? hostWidget.bar.fontFamily : Style.font.family
  readonly property real fontSize: Style.font.body
  readonly property color foreground: hostWidget.bar ? hostWidget.bar.barForeground : Commons.Color.bar.text
  readonly property int edgeGap: Style.spacing.xs
  readonly property int stripThickness: Math.max(hostWidget.barSize, (vertical ? pill.implicitWidth : pill.implicitHeight) + edgeGap * 2)

  color: "transparent"
  surfaceFormat.opaque: false
  exclusionMode: ExclusionMode.Ignore
  WlrLayershell.namespace: "omarchy-bar"
  WlrLayershell.layer: WlrLayer.Top
  WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
  mask: Region {}

  anchors {
    top: hud.barPosition === "top" || hud.vertical
    bottom: hud.barPosition === "bottom" || hud.vertical
    left: hud.barPosition === "left" || !hud.vertical
    right: hud.barPosition === "right" || !hud.vertical
  }

  implicitWidth: hud.vertical ? hud.stripThickness : 0
  implicitHeight: hud.vertical ? 0 : hud.stripThickness

  Rectangle {
    id: pill
    anchors.horizontalCenter: hud.vertical ? undefined : parent.horizontalCenter
    anchors.verticalCenter: hud.vertical ? parent.verticalCenter : undefined
    anchors.top: hud.barPosition === "top" ? parent.top : undefined
    anchors.bottom: hud.barPosition === "bottom" ? parent.bottom : undefined
    anchors.left: hud.barPosition === "left" ? parent.left : undefined
    anchors.right: hud.barPosition === "right" ? parent.right : undefined
    anchors.topMargin: hud.barPosition === "top" ? hud.edgeGap : 0
    anchors.bottomMargin: hud.barPosition === "bottom" ? hud.edgeGap : 0
    anchors.leftMargin: hud.barPosition === "left" ? hud.edgeGap : 0
    anchors.rightMargin: hud.barPosition === "right" ? hud.edgeGap : 0

    readonly property real padX: hud.vertical ? Style.spacing.xs : Style.spacing.xxl
    readonly property real padY: hud.vertical ? Style.spacing.xxl : Style.spacing.xs

    implicitWidth: sectionsGrid.implicitWidth + padX * 2
    implicitHeight: sectionsGrid.implicitHeight + padY * 2
    width: implicitWidth
    height: implicitHeight
    radius: Math.round(Math.min(width, height) * 0.25)
    color: hud.pillBackground

    GridLayout {
      id: sectionsGrid
      anchors.centerIn: parent
      columns: hud.vertical ? 1 : Math.max(1, hud.visibleItems.length)
      columnSpacing: 0
      rowSpacing: 0

      Repeater {
        model: hud.visibleItems

        Item {
          id: sectionSlot
          required property string modelData
          required property int index

          readonly property string prevId: index > 0 ? hud.visibleItems[index - 1] : ""
          readonly property bool indicatorPair: index > 0
            && HudModel.isIndicatorItem(prevId) && HudModel.isIndicatorItem(modelData)

          implicitWidth: moduleLoader.implicitWidth
          implicitHeight: moduleLoader.implicitHeight
          Layout.minimumWidth: implicitWidth
          Layout.preferredWidth: implicitWidth
          Layout.maximumWidth: implicitWidth
          Layout.minimumHeight: implicitHeight
          Layout.preferredHeight: implicitHeight
          Layout.maximumHeight: implicitHeight
          Layout.leftMargin: hud.vertical || index === 0 ? 0 : (indicatorPair ? Style.spacing.md : Style.spacing.xxxl)
          Layout.topMargin: !hud.vertical || index === 0 ? 0 : (indicatorPair ? Style.spacing.sm : Style.spacing.xxl)
          Layout.alignment: Qt.AlignCenter

          Loader {
            id: moduleLoader
            anchors.centerIn: parent
            sourceComponent: {
              if (sectionSlot.modelData === "workspace") return workspaceComponent
              if (sectionSlot.modelData === "date") return dateComponent
              if (sectionSlot.modelData === "weather") return weatherComponent
              if (sectionSlot.modelData === "nightlight") return nightlightComponent
              if (sectionSlot.modelData === "silent") return silentComponent
              if (sectionSlot.modelData === "caffeine") return caffeineComponent
              return null
            }
          }
        }
      }
    }
  }

  Component {
    id: workspaceComponent

    GridLayout {
      id: wsList
      columns: hud.vertical ? 1 : Math.max(1, hud.workspaces.length)
      columnSpacing: hud.vertical ? 0 : Style.spacing.md
      rowSpacing: hud.vertical ? Style.spacing.md : 0

      Repeater {
        model: hud.workspaces

        Item {
          id: wsEntry
          required property var modelData

          readonly property bool viewed: hud.hostWidget.isWorkspaceViewed(modelData)
          readonly property string label: hud.hostWidget.workspaceLabel(modelData)
          readonly property string glyph: hud.hostWidget.workspaceIcon(modelData)
          readonly property real indicatorOpacity: viewed ? 1 : 0.4

          opacity: indicatorOpacity
          Behavior on opacity {
            NumberAnimation {
              duration: Style.duration(120)
              easing.type: Easing.OutCubic
            }
          }

          implicitWidth: glyph !== "" ? Style.bar.iconCanvas
            : Math.max(Style.space(12), Math.min(wsLabelText.implicitWidth, Style.space(hud.vertical ? 24 : 90)))
          implicitHeight: Math.max(wsLabelText.implicitHeight, Style.bar.iconCanvas)
          Layout.minimumWidth: implicitWidth
          Layout.preferredWidth: implicitWidth
          Layout.maximumWidth: implicitWidth
          Layout.alignment: Qt.AlignCenter

          Text {
            id: wsLabelText
            anchors.fill: parent
            visible: wsEntry.glyph === "" && wsEntry.label !== ""
            textFormat: Text.PlainText
            text: wsEntry.label
            color: hud.foreground
            font.family: hud.fontFamily
            font.pixelSize: hud.fontSize
            font.bold: wsEntry.viewed
            renderType: Text.NativeRendering
            elide: Text.ElideRight
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
          }

          OpticalGlyph {
            visible: wsEntry.glyph !== ""
            width: Style.bar.iconCanvas
            height: Style.bar.iconCanvas
            anchors.centerIn: parent
            text: wsEntry.glyph
            fontFamily: hud.fontFamily
            fontSize: hud.fontSize
            paintedSize: Style.bar.iconSize
            color: hud.foreground
          }
        }
      }
    }
  }

  Component {
    id: dateComponent

    Item {
      implicitWidth: hud.vertical ? dateCol.implicitWidth : dateLine.implicitWidth
      implicitHeight: hud.vertical ? dateCol.implicitHeight : Math.max(dateLine.implicitHeight, Style.bar.iconCanvas)

      Text {
        id: dateLine
        visible: !hud.vertical
        anchors.centerIn: parent
        textFormat: Text.PlainText
        text: hud.hostWidget.dateDisplayText
        color: hud.foreground
        font.family: hud.fontFamily
        font.pixelSize: hud.fontSize
        renderType: Text.NativeRendering
      }

      Column {
        id: dateCol
        visible: hud.vertical
        anchors.centerIn: parent
        spacing: Style.space(1)

        Repeater {
          model: hud.hostWidget.verticalDateLines

          Text {
            required property string modelData
            anchors.horizontalCenter: parent.horizontalCenter
            textFormat: Text.PlainText
            text: modelData
            color: hud.foreground
            font.family: hud.fontFamily
            font.pixelSize: modelData.length > 3 ? hud.fontSize * 0.85 : hud.fontSize
            renderType: Text.NativeRendering
            horizontalAlignment: Text.AlignHCenter
          }
        }
      }
    }
  }

  Component {
    id: weatherComponent

    GridLayout {
      columns: hud.vertical ? 1 : 2
      columnSpacing: hud.vertical ? 0 : Style.spacing.xs
      rowSpacing: hud.vertical ? Style.space(2) : 0

      OpticalGlyph {
        visible: hud.hostWidget.weatherIcon !== ""
        width: Style.bar.iconCanvas
        height: Style.bar.iconCanvas
        Layout.minimumWidth: width
        Layout.preferredWidth: width
        Layout.minimumHeight: height
        Layout.preferredHeight: height
        Layout.alignment: Qt.AlignCenter
        text: hud.hostWidget.weatherIcon
        fontFamily: hud.fontFamily
        fontSize: hud.fontSize
        paintedSize: Style.bar.iconSize
        color: hud.foreground
      }

      Text {
        visible: hud.hostWidget.weatherTempText !== ""
        textFormat: Text.PlainText
        text: hud.hostWidget.weatherTempText
        color: hud.foreground
        font.family: hud.fontFamily
        font.pixelSize: hud.fontSize
        renderType: Text.NativeRendering
        Layout.alignment: Qt.AlignCenter
      }
    }
  }

  Component {
    id: nightlightComponent

    OpticalGlyph {
      width: Style.bar.iconCanvas
      height: Style.bar.iconCanvas
      text: "\u{f050e}"
      fontFamily: hud.fontFamily
      fontSize: hud.fontSize
      paintedSize: Style.bar.iconSize
      color: hud.foreground
    }
  }

  Component {
    id: silentComponent

    OpticalGlyph {
      width: Style.bar.iconCanvas
      height: Style.bar.iconCanvas
      text: "\u{f009b}"
      fontFamily: hud.fontFamily
      fontSize: hud.fontSize
      paintedSize: Style.bar.iconSize
      color: hud.foreground
    }
  }

  Component {
    id: caffeineComponent

    OpticalGlyph {
      width: Style.bar.iconCanvas
      height: Style.bar.iconCanvas
      text: "\u{ef59}"
      fontFamily: hud.fontFamily
      fontSize: hud.fontSize
      paintedSize: Style.bar.iconSize
      color: hud.foreground
    }
  }
}
