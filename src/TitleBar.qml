import QtQuick
import QtQuick.Layouts
import QtQuick.Dialogs
import QtQuick.Controls

Rectangle {
	// align to top of screen, fill full width
	Layout.fillWidth: true
	Layout.alignment: Qt.AlignTop | Qt.AlignLeft

	height: 20
	gradient: Gradient {
		GradientStop { position: 0.0; color: "#2d2d30" }
		GradientStop { position: 1.0; color: "#252526" }
	}

	RowLayout {
		Layout.leftMargin: 4
		Text {
			id: openText
			Layout.fillHeight: true

			font.pixelSize: 12
			text: "Open ... |"
			color: "#cccccc"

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
			color: "#cccccc"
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
			color: "#cccccc"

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
