import QtQuick
import QtQuick.Layouts
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "StopSearch.mjs" as Search
import "Departures.mjs" as SL

BarWidget {
  id: root
  moduleName: "ohshitnotgood.stockholm-traffic"
  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  property bool popupOpen: false
  property bool searching: false
  property var lookup: null
  property var searchHits: []
  property string searchStatus: ""

  function resetSearch() {
    debounce.stop()
    searchTimeout.stop()
    if (lookup) {
      const previous = lookup
      lookup = null
      previous.running = false
      previous.destroy()
    }
    searchHits = []
    searchStatus = ""
  }

  onSearchingChanged: if (!searching) resetSearch()

  Timer {
    id: searchTimeout
    interval: 5000
    onTriggered: {
      root.resetSearch()
      root.searchStatus = "searchFailed"
    }
  }

  Timer {
    id: debounce
    interval: 250
    onTriggered: {
      if (!root.searching || !root.popupOpen) return
      const query = stopSearch.text.trim()
      if (!query) return
      try {
        const job = root.traffic.lookupStop(root, query)
        root.lookup = job
        job.result.connect(function(hits, failed) {
          if (job !== root.lookup) return
          searchTimeout.stop()
          root.lookup = null
          job.destroy()
          root.searchHits = hits
          root.searchStatus = failed ? "searchFailed" : hits.length ? "" : "noStops"
        })
        searchTimeout.start()
        job.running = true
      } catch (error) {
        root.resetSearch()
        root.searchStatus = "searchFailed"
      }
    }
  }

  readonly property var traffic: bar?.shell?.serviceFor(moduleName) ?? null
  readonly property bool full: traffic?.full ?? false
  onFullChanged: if (full) searching = false

  function selectStop(index) {
    if (!traffic?.canEdit || index < 0 || index >= searchHits.length) return
    if (traffic.addStop(searchHits[index])) {
      searching = false
      modeFilter = ""
    } else {
      searchStatus = "duplicateStop"
    }
  }

  property string modeFilter: ""
  readonly property var visibleStops: {
    if (!traffic) return []
    const visible = []
    for (const stop of traffic.savedStops) {
      const worker = traffic.workers[stop.siteId]
      const rows = Search.stopRows(stop, worker?.areas ?? [])
      const filtered = modeFilter ? rows.filter(row => SL.matchesMode(row, modeFilter)) : rows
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

  readonly property string favoriteId: traffic?.favoriteId ?? ""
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
        onClicked: widget.traffic.saveFavorite(selected ? "" : departure.modelData.routeId)
      }
    }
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
    text: {
      if (!root.favoriteId) return strings.t("label")
      if (!root.favorite) return strings.t("favoriteUnavailable")
      const row = root.favorite.row
      return SL.barLabel(row, root.timeLabel(row.minutes))
    }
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
    contentWidth: popup.fittedContentWidth(Style.space(480))
    contentHeight: popup.fittedContentHeight(column.implicitHeight)

    Flickable {
      id: timetable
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

        Column {
          visible: root.favoriteId !== ""
          width: parent.width
          spacing: Style.space(6)

          TimetableText {
            text: strings.t("favorite")
            font.bold: true
            opacity: 0.75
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

          RowLayout {
            visible: !root.favorite
            width: parent.width
            TimetableText {
              Layout.fillWidth: true
              text: strings.t("favoriteUnavailable")
              wrapMode: Text.Wrap
            }
            Button {
              iconText: "★"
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
            stopSearch.forceActiveFocus()
          }
        }

        TextField {
          id: stopSearch
          width: parent.width
          visible: root.searching
          placeholderText: strings.t("searchStops")
          maximumLength: 100
          onAccepted: root.selectStop(matches.currentIndex)
          Keys.onDownPressed: if (matches.count) matches.incrementCurrentIndex()
          Keys.onUpPressed: if (matches.count) matches.decrementCurrentIndex()
          onTextEdited: {
            root.resetSearch()
            if (text.trim()) {
              root.searchStatus = "searching"
              debounce.restart()
            }
          }
          onVisibleChanged: if (!visible) clear()

          Shortcut {
            sequence: "Escape"
            context: Qt.WindowShortcut
            enabled: root.popupOpen && root.searching
            onActivated: root.searching = false
          }
        }

        TimetableText {
          visible: root.searching && root.searchStatus !== ""
          text: visible ? strings.t(root.searchStatus) : ""
          width: parent.width
          wrapMode: Text.Wrap
        }

        ListView {
          id: matches
          visible: root.searching && count > 0
          width: parent.width
          height: Math.min(count, 5) * hitHeight
          readonly property int hitHeight: root.rowHeight + Style.space(8)
          model: root.searchHits
          clip: true
          acceptedButtons: Qt.NoButton
          boundsBehavior: Flickable.StopAtBounds
          onCountChanged: {
            currentIndex = count ? 0 : -1
            positionViewAtBeginning()
          }

          WheelScroll {
            flickable: matches
            enabled: matches.count > 5
            stepHeight: matches.hitHeight
          }

          delegate: Item {
            id: hit
            required property int index
            required property var modelData
            width: matches.width
            height: matches.hitHeight
            Rectangle {
              anchors.fill: parent
              radius: Style.space(4)
              color: Commons.Color.accent
              opacity: hit.ListView.isCurrentItem ? 0.22 : 0
            }

            TimetableText {
              anchors.fill: parent
              anchors.margins: Style.space(4)
              verticalAlignment: Text.AlignVCenter
              elide: Text.ElideRight
              text: hit.modelData.name
            }

            MouseArea {
              id: hitMouse
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onPositionChanged: matches.currentIndex = hit.index
              onClicked: root.selectStop(hit.index)
            }
          }
        }
      }
    }
  }
}
