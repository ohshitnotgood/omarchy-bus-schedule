import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as Controls
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "../core/Api.mjs" as Transit

Column {
  id: planner
  required property var traffic
  required property var strings
  required property bool active
  property Item currentField: origin
  readonly property Item focusTarget: currentField.input
  property var request: null
  property var trips: []
  readonly property string routeId: trips.length ? trips[0].id : ""
  property string status: ""
  spacing: Style.space(10)

  component LabelText: Text {
    textFormat: Text.PlainText
    color: Commons.Color.popups.text
    font.family: Style.font.family
    font.pixelSize: Style.font.body
  }

  function resetTrips() {
    timeout.stop()
    if (request) {
      const old = request
      request = null
      old.running = false
      old.destroy()
    }
    trips = []
    status = ""
  }

  function plan() {
    resetTrips()
    if (!active || !origin.selectedStop || !destination.selectedStop) return
    const from = origin.selectedStop.siteId
    const to = destination.selectedStop.siteId
    if (from === to) {
      status = "sameStop"
      return
    }
    status = "planning"
    try {
      const job = traffic.planTrip(planner, from, to)
      request = job
      job.result.connect(function(results, failed) {
        if (job !== planner.request) return
        timeout.stop()
        planner.request = null
        job.destroy()
        planner.trips = results
        planner.status = failed ? "planFailed" : results.length ? "" : "noTrips"
      })
      timeout.start()
      job.running = true
    } catch (error) {
      resetTrips()
      status = "planFailed"
    }
  }

  onActiveChanged: {
    if (!active) {
      resetTrips()
    } else if (origin.selectedStop && destination.selectedStop) {
      plan()
    } else {
      Qt.callLater(function() {
        if (planner.active && !origin.activeFocus && !destination.activeFocus)
          (origin.selectedStop ? destination : origin).focusInput()
      })
    }
  }

  Timer {
    id: timeout
    interval: 17000
    onTriggered: {
      planner.resetTrips()
      planner.status = "planFailed"
    }
  }

  RowLayout {
    width: parent.width
    spacing: Style.space(8)
    LabelText {
      Layout.alignment: Qt.AlignTop
      Layout.topMargin: Style.space(8)
      Layout.preferredWidth: Style.space(46)
      text: planner.strings.t("fromLabel")
      font.bold: true
    }
    StopField {
      id: origin
      input.KeyNavigation.tab: destination.input
      Layout.fillWidth: true
      traffic: planner.traffic
      strings: planner.strings
      active: planner.active
      placeholder: planner.strings.t("from")
      resultsHost: suggestions
      showResults: planner.currentField === origin
      onFocused: planner.currentField = origin
      onEdited: planner.resetTrips()
      onChosen: {
        if (!destination.selectedStop) destination.focusInput()
        planner.plan()
      }
    }
  }

  RowLayout {
    width: parent.width
    spacing: Style.space(8)
    LabelText {
      Layout.alignment: Qt.AlignTop
      Layout.topMargin: Style.space(8)
      Layout.preferredWidth: Style.space(46)
      text: planner.strings.t("toLabel")
      font.bold: true
    }
    StopField {
      id: destination
      input.KeyNavigation.backtab: origin.input
      Layout.fillWidth: true
      traffic: planner.traffic
      strings: planner.strings
      active: planner.active
      placeholder: planner.strings.t("to")
      resultsHost: suggestions
      showResults: planner.currentField === destination
      onFocused: planner.currentField = destination
      onEdited: planner.resetTrips()
      onChosen: {
        if (!origin.selectedStop) origin.focusInput()
        planner.plan()
      }
    }
  }

  // Keep both inputs in place while results change or focus moves.
  Column {
    id: suggestions
    width: parent.width
    spacing: Style.space(4)
  }

  RowLayout {
    width: parent.width
    visible: planner.status !== "" || planner.trips.length > 0
    LabelText {
      Layout.fillWidth: true
      wrapMode: Text.Wrap
      text: planner.status ? planner.strings.t(planner.status) : planner.strings.t("journeys").arg(Transit.api.city)
      font.pixelSize: Style.font.caption
      opacity: 0.8
    }
    Controls.Button {
      id: favoriteLink
      readonly property bool marked: planner.traffic?.favoriteId === planner.routeId
      visible: planner.routeId !== ""
      enabled: !!planner.traffic?.favoriteReady
      text: planner.strings.t(marked ? "tripMarked" : "markTrip")
      padding: 0
      verticalPadding: Style.space(4)
      background: null
      contentItem: LabelText {
        text: favoriteLink.text
        font.pixelSize: Style.font.caption
        font.underline: true
        color: Commons.Color.accent
        opacity: favoriteLink.hovered || favoriteLink.visualFocus ? 1 : 0.85
      }
      HoverHandler { cursorShape: Qt.PointingHandCursor }
      Controls.ToolTip.visible: hovered && marked
      Controls.ToolTip.text: planner.strings.t("removeFavorite")
      onClicked: {
        if (marked) planner.traffic.saveFavorite("")
        else planner.traffic.saveFavorite(planner.routeId, planner.trips)
      }
    }
    Button {
      visible: planner.status !== "planning" && planner.status !== "sameStop"
      Layout.minimumWidth: implicitWidth
      text: planner.strings.t("refresh")
      Accessible.name: text
      horizontalPadding: Style.space(4)
      fontSize: Style.font.caption
      verticalPadding: Style.space(3)
      onClicked: planner.plan()
    }
  }

  LabelText {
    visible: planner.traffic?.favoriteFailed ?? false
    text: planner.strings.t("favoriteFailed")
  }

  Repeater {
    model: planner.trips
    delegate: TripCard {
      width: planner.width
      traffic: planner.traffic
      strings: planner.strings
    }
  }
}
