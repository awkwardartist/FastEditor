import QtQuick
import QtQuick.Layouts
import "."

Window {
	width: 640
	height: 480
	visible: true
	title: Application.name

	ColumnLayout {
		anchors.fill: parent

		TitleBar { id: titleBar }

		// the text input box
		Rectangle {
			Layout.fillWidth: true
			Layout.fillHeight: true

			// key handling (pass to C++ backend)
			focus: true
			Keys.onPressed: (event) => {
				const mods = event.modifiers

				var ctrl = (mods & Qt.ControlModifier)
				var shift = (mods & Qt.ShiftModifier)
				var alt = (mods & Qt.AltModifier)

				if(event.key == Qt.Key_Return) bufferCtl.write("\n")
				else if(event.text.length == 1) {
					// update buffer
					if(bufferCtl.write(event.text)) {
						console.log("Wrote: " + event.text)
						bufferText.data = bufferCtl.contents
					}
				}
				event.accepted = true
			}

			Text {
				id: bufferText

				anchors.fill: parent
				wrapMode: Text.WordWrap
				font.pixelSize: 12
				color: "black"

				property string data: ""
				text: data
			}
		}
	}
}
