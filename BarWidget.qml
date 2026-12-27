import QtQuick
import QtQuick.Layouts
import qs.Commons
import qs.Commons as Commons
import qs.Ui

BarWidget {
  id: root
  moduleName: "ohshitnotgood.stockholm-traffic"
  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  property bool popupOpen: false
  property bool searching: false
  onPopupOpenChanged: if (!popupOpen) searching = false

  readonly property var stops: [
    { name: "Vasjöbacken", departures: [
      { line: "540", destination: "Sollentuna Centrum", minutes: 3 },
      { line: "510", destination: "Edsviken", minutes: 5 }
    ] },
    { name: "Sollentuna Centrum", departures: [
      { line: "179", destination: "Vällingby", minutes: 3 },
      { line: "510", destination: "Edsviken", minutes: 5 }
    ] }
  ]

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
    contentWidth: popup.fittedContentWidth(Style.space(380))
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

        Repeater {
          model: root.stops.slice(0, 5)

          Item {
            id: stop
            required property var modelData
            width: column.width
            implicitHeight: stopContent.implicitHeight + Style.space(12)

            HoverHandler { id: stopHover }

            Rectangle {
              anchors.fill: parent
              radius: Style.space(4)
              color: Commons.Color.accent
              opacity: stopHover.hovered ? 0.16 : 0

              Behavior on opacity {
                NumberAnimation {
                  duration: Style.duration(100)
                  easing.type: Easing.OutCubic
                }
              }
            }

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

              Repeater {
                model: stop.modelData.departures

                RowLayout {
                  id: departure
                  required property var modelData
                  width: stopContent.width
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
                    text: strings.tn("minutes", minutes).arg(Commons.I18n.formatNumber(minutes))
                    font.bold: true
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
