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
  property string statusKey: ""

  onPopupOpenChanged: {
    searching = false
    stops = []
    statusKey = popupOpen ? "loading" : ""
    requestLoader.active = popupOpen
  }

  // A fresh process per opening. Closing destroys it and its response handler.
  Loader {
    id: requestLoader
    active: false
    sourceComponent: Component {
      Process {
        command: new SL.DepartureRequest("9091001001001080").command()
        running: true
        stdout: StdioCollector {
          waitForEnd: true
          onStreamFinished: {
            try {
              const response = new SL.DepartureResponse(text)
              root.stops = response.busStops()
              root.statusKey = root.stops.length ? "" : "empty"
            } catch (error) {
              root.statusKey = "failed"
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
    contentWidth: popup.fittedContentWidth(Style.space(420))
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
          model: root.stops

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
