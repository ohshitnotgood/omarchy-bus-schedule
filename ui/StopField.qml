import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui

Column {
  id: root
  required property var traffic
  required property var strings
  required property string placeholder
  required property bool active
  property var selectedStop: null
  readonly property alias input: stopSearch
  property Item resultsHost: root
  property bool showResults: true
  signal chosen(var hit)
  signal edited()
  signal focused()
  signal cancelled()
  spacing: Style.space(4)

  component TimetableText: Text {
    textFormat: Text.PlainText
    color: Commons.Color.popups.text
    font.family: Style.font.family
    font.pixelSize: Style.font.body
  }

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

  onActiveChanged: if (!active) resetSearch()

  function focusInput() {
    stopSearch.forceActiveFocus()
    stopSearch.selectAll()
  }

  function selectStop(index) {
    if (index < 0 || index >= searchHits.length) return
    const hit = searchHits[index]
    resetSearch()
    stopSearch.text = hit.name
    selectedStop = hit
    chosen(hit)
  }

  function clear() {
    resetSearch()
    selectedStop = null
    stopSearch.clear()
  }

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
      if (!root.active) return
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

  TextField {
    id: stopSearch
    width: parent.width
    placeholderText: root.placeholder
    Accessible.name: root.placeholder
    maximumLength: 120
    onAccepted: root.selectStop(matches.currentIndex)
    Keys.onDownPressed: if (matches.count) matches.incrementCurrentIndex()
    Keys.onUpPressed: if (matches.count) matches.decrementCurrentIndex()
    onTextEdited: {
      root.resetSearch()
      root.selectedStop = null
      root.edited()
      if (text.trim().length > 100) {
        root.searchStatus = "tooLong"
      } else if (text.trim()) {
        root.searchStatus = "searching"
        debounce.restart()
      }
    }
    onActiveFocusChanged: if (activeFocus) root.focused()

    Keys.onEscapePressed: {
      root.resetSearch()
      root.cancelled()
    }

  }

  TimetableText {
    parent: root.resultsHost
    visible: root.active && root.showResults && root.searchStatus !== ""
    text: visible ? strings.t(root.searchStatus) : ""
    width: parent.width
    wrapMode: Text.Wrap
  }

  ListView {
    id: matches
    parent: root.resultsHost
    visible: root.active && root.showResults && count > 0
    width: parent.width
    height: Math.min(count, 5) * hitHeight
    readonly property int hitHeight: Style.space(22) + Style.space(8)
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
