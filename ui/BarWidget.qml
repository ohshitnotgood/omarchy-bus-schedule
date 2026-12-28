import QtQuick
import QtQuick.Layouts
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "../core/StopSearch.mjs" as Search
import "../core/Departures.mjs" as Departures
import "../core/Api.mjs" as Transit
import "../core/TripPlanner.mjs" as Planner

BarWidget {
  id: root
  moduleName: "ohshitnotgood.stockholm-traffic"
  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  property bool popupOpen: false
  property bool searching: false
  property bool planning: false
  onPlanningChanged: {
    searching = false
    timetable.contentY = 0
  }

  readonly property var traffic: bar?.shell?.serviceFor(moduleName) ?? null
  readonly property bool full: traffic?.full ?? false
  onFullChanged: if (full) searching = false

  property string modeFilter: ""
  readonly property var visibleStops: {
    if (!traffic) return []
    const visible = []
    for (const stop of traffic.savedStops) {
      const worker = traffic.workers[stop.siteId]
      const rows = Search.stopRows(stop, worker?.areas ?? [])
      const filtered = modeFilter ? rows.filter(row => Departures.matchesMode(row, modeFilter)) : rows
      if (rows.length && !filtered.length) continue
      const status = worker?.failed || worker?.stale ? (rows.length ? "stale" : "failed")
        : !worker?.ready ? "loading" : !rows.length ? "empty" : ""
      visible.push({ stop: stop, departures: filtered, status: status })
    }
    return visible
  }
  readonly property string statusKey: {
    if (!traffic || traffic.failed) return "failed"
    if (traffic.stopWriteFailed) return "stopSaveFailed"
    if (!traffic.stopsReady) return "loading"
    return traffic.savedStops.length && !visibleStops.length ? "empty" : ""
  }

  readonly property string favoriteId: traffic?.departureId ?? ""
  readonly property bool tripSelected: !!traffic?.tripEndpoints
  readonly property var favoriteTrip: tripSelected ? traffic.favoriteTrip : null
  readonly property var favorite: {
    if (!favoriteId) return null
    for (const stop of traffic.sources) {
      const worker = traffic.workers[stop.siteId]
      const rows = Search.stopRows(stop, worker?.areas ?? [])
      const row = rows.find(d => d.nextForRoute && d.routeId === favoriteId)
      if (row) return { stop: stop.name, row: row }
    }
    return null
  }

  function timeLabel(minutes) {
    return minutes === 0 ? strings.t("now")
      : strings.tn("minutes", minutes).arg(Commons.I18n.formatNumber(minutes))
  }

  onPopupOpenChanged: {
    searching = false
    if (popupOpen && traffic) traffic.reloadCaches()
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

  readonly property int rowHeight: Math.ceil(departureFont.height) + Style.space(6)

  function starLabel(selected) {
    return strings.t(selected ? "removeFavorite" : "setFavorite")
  }

  component DepartureRow: Item {
    id: departure
    required property var modelData
    required property var widget
    height: widget.rowHeight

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
        text: widget.timeLabel(departure.modelData.minutes)
        font.bold: true
      }

      TimetableText {
        Layout.preferredWidth: Style.space(32)
        horizontalAlignment: Text.AlignRight
        text: departure.modelData.track || "—"
      }

      Button {
        Layout.preferredWidth: Style.space(26)
        Layout.preferredHeight: departure.height
        horizontalPadding: 0
        verticalPadding: 0
        enabled: !!widget.traffic?.favoriteReady &&
          (selected || widget.favoriteId !== departure.modelData.routeId)
        selected: departure.modelData.nextForRoute && widget.favoriteId === departure.modelData.routeId
        iconText: selected ? "★" : "☆"
        iconSize: Style.font.body
        tooltipText: widget.starLabel(selected)
        Accessible.name: tooltipText
        onClicked: widget.traffic.saveFavorite(selected ? "" : "departure:" + departure.modelData.routeId)
      }
    }
  }

  readonly property var translations: strings

  function close() {
    popupOpen = false
  }

  Commons.Translations {
    id: strings
    directory: Qt.resolvedUrl("../i18n")
  }

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: {
      if (root.tripSelected) {
        if (!root.favoriteTrip) return strings.t("favoriteUnavailable")
        const mins = Planner.minutesToBoard(root.favoriteTrip, root.traffic.nowMs)
        const countdown = mins === null ? "—" : mins < 0 ? strings.t("departed") : root.timeLabel(mins)
        return Planner.tripBarLabel(root.favoriteTrip, countdown) + (root.traffic.tripFailed ? " ⚠" : "")
      }
      if (!root.favoriteId) return Transit.api.shortName
      if (!root.favorite) return strings.t("favoriteUnavailable")
      const row = root.favorite.row
      return Departures.barLabel(row, root.timeLabel(row.minutes), root.favorite.stop)
    }
    tooltipText: strings.t("tooltip")
    onPressed: function(mouseButton) {
      if (mouseButton === Qt.LeftButton)
        root.popupOpen = !root.popupOpen
    }
  }

  KeyboardPanel {
    id: popup
    anchorItem: root
    bar: root.bar
    owner: root
    open: root.popupOpen
    focusTarget: root.planning ? tripPlanner.focusTarget
      : root.searching ? stopSearch.input : timetable
    contentWidth: popup.fittedContentWidth(Style.space(480))
    contentHeight: popup.fittedContentHeight(column.implicitHeight)

    Flickable {
      id: timetable
      Keys.onEscapePressed: root.close()
      anchors.fill: parent
      acceptedButtons: Qt.NoButton
      interactive: contentHeight > height
      contentWidth: width
      contentHeight: column.implicitHeight
      onContentHeightChanged: {
        if (root.searching) contentY = Math.max(0, contentHeight - height)
      }
      clip: true
      boundsBehavior: Flickable.StopAtBounds

      WheelScroll {
        flickable: timetable
        enabled: timetable.interactive
      }

      Column {
        id: column
        width: parent.width
        spacing: Style.space(12)

        TimetableText {
          text: Transit.api.title
          font.pixelSize: Style.font.subtitle
          font.bold: true
        }

        RowLayout {
          width: parent.width
          spacing: Style.space(6)

          Repeater {
            model: ["departures", "planner"]
            Button {
              required property int index
              required property string modelData
              Layout.fillWidth: true
              Layout.preferredWidth: 1
              Layout.preferredHeight: Style.space(34)
              fontSize: Style.font.body
              text: strings.t(modelData)
              selected: root.planning === (index === 1)
              bordered: true
              onClicked: root.planning = index === 1
            }
          }
        }

        TripPlanner {
          id: tripPlanner
          width: parent.width
          visible: root.planning
          active: root.planning && root.popupOpen
          traffic: root.traffic
          strings: root.translations
        }

        Column {
          width: parent.width
          visible: !root.planning
          spacing: Style.space(12)
          RowLayout {
            width: parent.width
            spacing: Style.space(6)

            Repeater {
              model: Transit.api.filters

              Button {
                required property var modelData
                Layout.fillWidth: true
                text: modelData.label || strings.t(modelData.key)
                fontSize: Style.font.body
                verticalPadding: Style.space(5)
                horizontalPadding: Style.space(6)
                bordered: false
                selected: root.modeFilter === modelData.mode
                onClicked: root.modeFilter = modelData.mode
              }
            }
          }

          Column {
            visible: root.favoriteId !== "" || root.tripSelected
            width: parent.width
            spacing: Style.space(6)

            RowLayout {
              width: parent.width
              TimetableText {
                Layout.fillWidth: true
                text: strings.t("favorite")
                font.bold: true
                opacity: 0.75
              }
              Button {
                visible: !!root.favoriteTrip
                text: strings.t("removeFavorite")
                fontSize: Style.font.caption
                verticalPadding: Style.space(2)
                enabled: !!root.traffic?.favoriteReady
                onClicked: root.traffic.saveFavorite("")
              }
            }

            Rectangle {
              width: parent.width
              height: 1
              color: Commons.Color.popups.text
              opacity: 0.18
            }

            TimetableText {
              visible: !!root.favorite
              x: Style.space(6)
              text: root.favorite?.stop ?? ""
              font.bold: true
            }

            Repeater {
              model: root.favorite ? [root.favorite.row] : []
              DepartureRow {
                widget: root
                x: Style.space(6)
                width: column.width - Style.space(12)
              }
            }

            Repeater {
              model: root.favoriteTrip ? [root.favoriteTrip] : []
              TripCard {
                width: column.width
                traffic: root.traffic
                strings: root.translations
              }
            }

            TimetableText {
              visible: root.tripSelected && root.traffic.tripFailed
              text: strings.t("tripRefreshFailed")
              width: parent.width
              wrapMode: Text.Wrap
            }

            RowLayout {
              visible: !root.favorite && !root.favoriteTrip
              width: parent.width
              TimetableText {
                Layout.fillWidth: true
                text: strings.t("favoriteUnavailable")
                wrapMode: Text.Wrap
              }
              Button {
                iconText: root.tripSelected ? "" : "★"
                text: root.tripSelected ? strings.t("removeFavorite") : ""
                selected: true
                tooltipText: strings.t("removeFavorite")
                Accessible.name: tooltipText
                enabled: root.traffic?.favoriteReady ?? false
                onClicked: root.traffic.saveFavorite("")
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

          TimetableText {
            visible: root.traffic?.favoriteFailed ?? false
            text: strings.t("favoriteFailed")
            width: parent.width
            wrapMode: Text.Wrap
          }

          Repeater {
            model: root.planning ? [] : root.visibleStops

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

                RowLayout {
                  width: parent.width
                  TimetableText {
                    Layout.fillWidth: true
                    text: stop.modelData.stop.name
                    elide: Text.ElideRight
                    font.bold: true
                  }
                  Button {
                    iconText: "󰆴"
                    tooltipText: strings.t("deleteStop")
                    Accessible.name: tooltipText
                    enabled: root.traffic?.canEdit ?? false
                    onClicked: root.traffic.removeStop(stop.modelData.stop)
                  }
                }

                TimetableText {
                  visible: stop.modelData.status !== ""
                  text: visible ? strings.t(stop.modelData.status) : ""
                  width: parent.width
                  wrapMode: Text.Wrap
                }

                ListView {
                  id: departures
                  width: stopContent.width
                  height: Math.min(count, 7) * root.rowHeight
                  clip: true
                  interactive: count > 7
                  acceptedButtons: Qt.NoButton
                  boundsBehavior: Flickable.StopAtBounds
                  model: stop.modelData.departures

                  WheelScroll {
                    flickable: departures
                    enabled: departures.interactive
                    stepHeight: root.rowHeight
                  }

                  delegate: DepartureRow {
                    widget: root
                    width: departures.width
                  }
                }
              }
            }
          }

          TimetableText {
            visible: root.full
            text: strings.t("stopLimit")
            width: parent.width
            wrapMode: Text.Wrap
            opacity: 0.75
          }

          Button {
            width: parent.width
            visible: !root.searching && !root.full
            enabled: root.traffic?.canEdit ?? false
            text: strings.t("addStop")
            bordered: true
            onClicked: {
              root.searching = true
              stopSearch.focusInput()
            }
          }

          StopField {
            id: stopSearch
            width: parent.width
            visible: root.searching
            active: root.popupOpen && root.searching
            traffic: root.traffic
            strings: root.translations
            placeholder: root.translations.t("searchStops")
            onActiveChanged: if (!active) clear()
            onChosen: function(hit) {
              if (root.traffic.addStop(hit)) {
                root.searching = false
                root.modeFilter = ""
              } else {
                searchStatus = "duplicateStop"
              }
            }
            onCancelled: root.searching = false
          }
        }
      }
    }
  }
}
