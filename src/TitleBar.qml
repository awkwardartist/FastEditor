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
				enabled: true

				onClicked: {
					openFileDialog.open()	
				}
			}

			FileDialog {
				id: openFileDialog
				title: "Open a text file"

				onAccepted: {
					bufferCtl.filePath = selectedFile.toString()
					if(!bufferCtl.read()) {
						console.log("File path " + selectedFile + " unreadable?")
					}
				}
			}
		}
	}
}
