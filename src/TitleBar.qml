import QtQuick
import QtQuick.Layouts
import QtQuick.Dialogs
import QtQuick.Controls

Rectangle {
	// align to top of screen, fill full width
	Layout.fillWidth: true
	Layout.alignment: Qt.AlignTop | Qt.AlignLeft

	height: 20
	color: "#1e1e2e"

	RowLayout {
		Text {
			id: openText
			Layout.fillHeight: true

			font.pixelSize: 12
			text: "Open ... |"
			color: "white"

			MouseArea {
				anchors.fill: parent
				hoverEnabled: true
				cursorShape: Qt.PointingHandCursor
				enabled: true

				onClicked: {
					openFileDialog.open()
				}
			}
		}
		Text {
			id: saveText
			Layout.fillHeight: true

			font.pixelSize: 12
			text: "Save ... |"
			color: "white"
			MouseArea {
				anchors.fill: parent
				hoverEnabled: true
				cursorShape: Qt.PointingHandCursor
				enabled: true

				onClicked: {
					if(bufferCtl.fileOpen())
						bufferCtl.flush()
					else saveFileDialog.open()
				}
			}
		}
		Text {
			id: saveAsText
			Layout.fillHeight: true

			font.pixelSize: 12
			text: "Save As ... |"
			color: "white"

			MouseArea {
				anchors.fill: parent
				hoverEnabled: true
				cursorShape: Qt.PointingHandCursor
				enabled: true

				onClicked: saveFileDialog.open()
			}
		}
	}
}
