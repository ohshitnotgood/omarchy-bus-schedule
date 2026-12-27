import QtQuick
import QtQuick.Layouts
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import Quickshell.Io
import "Departures.mjs" as SL

BarWidget {
  id: root
  moduleName: "ohshitnotgood.stockholm-traffic"
  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  property bool popupOpen: false
  property bool searching: false
  property var stops: []
  property string modeFilter: ""
  readonly property var visibleStops: {
    if (!modeFilter) return stops
    return stops.map(stop => ({
      name: stop.name,
      departures: stop.departures.filter(row => row.mode === root.modeFilter)
    })).filter(stop => stop.departures.length > 0)
  }
  readonly property var traffic: bar?.shell?.serviceFor(moduleName) ?? null
  property bool cacheReady: false
  property bool stale: false
  readonly property string statusKey: {
    if (!traffic || traffic.failed || stale)
      return stops.length ? "stale" : "failed"
    if (!cacheReady) return "loading"
    return visibleStops.length ? "" : "empty"
  }

  onPopupOpenChanged: {
    searching = false
    if (!popupOpen) {
      stops = []
      cacheReady = false
      stale = false
    }
  }

  // The reader exists only while this popup is open. Its initial load and
  // subsequent reloads both go through the same on-disk snapshot.
  Loader {
    active: root.popupOpen && !!root.traffic
    sourceComponent: Component {
      Item {
        id: session
        property var service: root.traffic
        Component.onCompleted: service.openPopups++
        Component.onDestruction: if (service) service.openPopups--

        Connections {
          target: session.service
          function onCacheUpdated() { reader.reload() }
        }

        FileView {
          id: reader
          path: session.service ? session.service.cachePath : ""
          preload: true
          printErrors: false
          onLoaded: {
            try {
              const snapshot = JSON.parse(text())
              const age = Date.now() - snapshot.fetchedAt
              if (!Number.isFinite(snapshot.fetchedAt) || age < 0)
                throw new Error("Invalid cache timestamp")
              const response = new SL.DepartureResponse(snapshot.departures)
              const next = response.stopsByArea(snapshot.fetchedAt)
              // Avoid resetting scroll positions on identical refreshes.
              if (JSON.stringify(next) !== JSON.stringify(root.stops))
                root.stops = next
              root.cacheReady = true
              root.stale = age > 45000
            } catch (error) {
              root.stale = true
            }
          }
        }
      }
    }
  }

  FontMetrics {
    id: departureFont
    font.family: Style.font.family
    font.pixelSize: Style.font.body
    font.bold: true
  }

  component TimetableText: Text {
    textFormat: Text.PlainText
    color: Commons.Color.popups.text
    font.family: Style.font.family
    font.pixelSize: Style.font.body
  }

  function close() {
    popupOpen = false
  }

  Translations {
    id: strings
    directory: Qt.resolvedUrl("i18n")
  }

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: strings.t("label")
    tooltipText: strings.t("tooltip")
    onPressed: function(mouseButton) {
      if (mouseButton === Qt.LeftButton)
        root.popupOpen = !root.popupOpen
    }
  }

  PopupCard {
    id: popup
    anchorItem: root
    bar: root.bar
    owner: root
    open: root.popupOpen
    contentWidth: popup.fittedContentWidth(Style.space(448))
    contentHeight: popup.fittedContentHeight(column.implicitHeight)

    Flickable {
      anchors.fill: parent
      contentWidth: width
      contentHeight: column.implicitHeight
      clip: true
      boundsBehavior: Flickable.StopAtBounds

      Column {
        id: column
        width: parent.width
        spacing: Style.space(12)

        TimetableText {
          text: strings.t("title")
          font.pixelSize: Style.font.subtitle
          font.bold: true
        }

        RowLayout {
          width: parent.width
          spacing: Style.space(6)

          Repeater {
            model: [
              { mode: "", key: "allModes" },
              { mode: "M", key: "metros" },
              { mode: "B", key: "buses" }
            ]

            Button {
              required property var modelData
              Layout.fillWidth: true
              text: strings.t(modelData.key)
              bordered: true
              selected: root.modeFilter === modelData.mode
              onClicked: root.modeFilter = modelData.mode
            }
          }
        }

        TimetableText {
          text: strings.t("stops")
          font.bold: true
          opacity: 0.75
        }

        TimetableText {
          visible: root.statusKey !== ""
          text: visible ? strings.t(root.statusKey) : ""
          width: parent.width
          wrapMode: Text.Wrap
        }

        Repeater {
          model: root.visibleStops

          Item {
            id: stop
            required property var modelData
            width: column.width
            implicitHeight: stopContent.implicitHeight + Style.space(12)

            Rectangle {
              width: parent.width
              height: 1
              color: Commons.Color.popups.text
              opacity: 0.18
            }

            Column {
              id: stopContent
              anchors.centerIn: parent
              width: parent.width - Style.space(12)
              spacing: Style.space(6)

              TimetableText {
                text: stop.modelData.name
                font.bold: true
              }

              ListView {
                id: departures
                readonly property int rowHeight: Math.ceil(departureFont.height) + Style.space(6)
                width: stopContent.width
                height: Math.min(count, 7) * rowHeight
                clip: true
                interactive: count > 7
                boundsBehavior: Flickable.StopAtBounds
                snapMode: ListView.SnapToItem
                model: stop.modelData.departures

                delegate: Item {
                  id: departure
                  required property var modelData
                  width: departures.width
                  height: departures.rowHeight

                  HoverHandler { id: rowHover }

                  Rectangle {
                    anchors.fill: parent
                    radius: Style.space(4)
                    color: Commons.Color.accent
                    opacity: rowHover.hovered ? 0.16 : 0

                    Behavior on opacity {
                      NumberAnimation {
                        duration: Style.duration(rowHover.hovered ? 60 : 40)
                        easing.type: Easing.OutCubic
                      }
                    }
                  }

                  RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: Style.space(3)
                    anchors.rightMargin: Style.space(3)
                    spacing: Style.space(10)

                    TimetableText {
                      Layout.preferredWidth: Style.space(18)
                      text: departure.modelData.mode
                      font.bold: true
                    }

                    TimetableText {
                      Layout.preferredWidth: Style.space(40)
                      text: departure.modelData.line
                      font.bold: true
                    }

                    TimetableText {
                      Layout.fillWidth: true
                      text: departure.modelData.destination
                      elide: Text.ElideRight
                    }

                    TimetableText {
                      readonly property int minutes: departure.modelData.minutes
                      text: minutes === 0 ? strings.t("now") : strings.tn("minutes", minutes).arg(Commons.I18n.formatNumber(minutes))
                      font.bold: true
                    }

                    TimetableText {
                      Layout.preferredWidth: Style.space(32)
                      horizontalAlignment: Text.AlignRight
                      text: departure.modelData.track || "—"
                    }
                  }
                }
              }
            }
          }
        }

        Button {
          width: parent.width
          visible: !root.searching
          text: strings.t("addStop")
          bordered: true
          onClicked: {
            root.searching = true
            stopSearch.forceActiveFocus()
          }
        }

        TextField {
          id: stopSearch
          width: parent.width
          visible: root.searching
          placeholderText: strings.t("searchStops")
          onVisibleChanged: if (!visible) clear()

          Shortcut {
            sequence: "Escape"
            context: Qt.WindowShortcut
            enabled: root.popupOpen && root.searching
            onActivated: root.searching = false
          }
        }
      }
    }
  }
}
