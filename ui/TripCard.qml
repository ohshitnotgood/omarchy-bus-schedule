import QtQuick
import QtQuick.Layouts
import qs.Commons
import qs.Commons as Commons
import "../core/TripPlanner.mjs" as Planner

Rectangle {
  id: card
  required property var modelData
  required property var traffic
  required property var strings
  height: details.implicitHeight + Style.space(22)
  radius: Style.space(8)
  color: "transparent"
  border.color: Commons.Color.popups.border

  component LabelText: Text {
    textFormat: Text.PlainText
    color: Commons.Color.popups.text
    font.family: Style.font.family
    font.pixelSize: Style.font.body
  }

  Column {
    id: details
    anchors.centerIn: parent
    width: parent.width - Style.space(24)
    spacing: Style.space(8)

    RowLayout {
      width: parent.width
      LabelText {
        text: (card.modelData.start || "—") + " → " + (card.modelData.end || "—")
        font.pixelSize: Style.font.subtitle
        font.bold: true
      }
      LabelText {
        Layout.fillWidth: true
        readonly property int minutes: card.modelData.minutes
        text: "(" + card.strings.tn("minutes", minutes).arg(Commons.I18n.formatNumber(minutes)) + ")"
        opacity: 0.8
      }
      LabelText {
        readonly property var remaining: Planner.minutesToPickup(card.modelData, card.traffic?.nowMs ?? Date.now())
        text: remaining === null ? "—" : remaining < 0 ? card.strings.t("departed")
          : remaining === 0 ? card.strings.t("now")
          : card.strings.tn("minutes", remaining).arg(Commons.I18n.formatNumber(remaining))
        font.bold: true
        color: Commons.Color.accent
      }
    }

    Repeater {
      model: card.modelData.legs
      delegate: RowLayout {
        id: leg
        required property var modelData
        width: details.width
        spacing: Style.space(10)

        LabelText {
          Layout.preferredWidth: Style.space(68)
          Layout.alignment: Qt.AlignTop
          wrapMode: Text.Wrap
          color: Commons.Color.accent
          font.bold: true
          text: leg.modelData.walk ? card.strings.t("walk") : leg.modelData.line || "—"
        }

        Column {
          Layout.fillWidth: true
          spacing: Style.space(3)
          LabelText {
            width: parent.width
            text: leg.modelData.from + " → " + leg.modelData.to
            wrapMode: Text.Wrap
          }
          LabelText {
            width: parent.width
            visible: text !== ""
            font.pixelSize: Style.font.caption
            opacity: 0.78
            wrapMode: Text.Wrap
            text: [
              card.modelData.legs.length > 1 ? leg.modelData.start : "",
              leg.modelData.platform ? card.strings.t("platform").arg(leg.modelData.platform) : "",
              leg.modelData.direction !== leg.modelData.to && leg.modelData.direction
                ? card.strings.t("towards").arg(leg.modelData.direction) : ""
            ].filter(Boolean).join(" · ")
          }
        }
      }
    }
  }
}
