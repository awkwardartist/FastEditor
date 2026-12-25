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

			TextEdit {
				id: bufferText

				// focused TextEdit gives us the blinking caret
				focus: true
				cursorPosition: bufferCtl.pos

				anchors.fill: parent
				wrapMode: Text.WordWrap
				font.pixelSize: 12
				color: "black"

				text: bufferCtl.contents

				// key handling (pass to C++ backend)
				Keys.onPressed: (event) => {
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
			}
		}
	}
}
