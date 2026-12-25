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

				switch(event.key) {
					case Qt.Key_Return: bufferCtl.write("\n"); break
					case Qt.Key_Left: bufferCtl.seek(-1); break
					case Qt.Key_Right: bufferCtl.seek(1); break
					case Qt.Key_Backspace: bufferCtl.removeChar(); break
					default:
						if(event.text.length == 1) {
							// update buffer
							if(bufferCtl.insert(event.text)) {
								console.log("Inserted: " + event.text)
							}
						}
						break
				}
				event.accepted = true
			}

			Text {
				id: bufferText

				anchors.fill: parent
				wrapMode: Text.WordWrap
				font.pixelSize: 12
				color: "black"

				text: bufferCtl.contents
			}
		}
	}
}
