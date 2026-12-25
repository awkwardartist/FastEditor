import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Dialogs
import "."

Window {
	width: 640
	height: 480
	visible: true
	title: Application.name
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
	FileDialog {
		id: saveFileDialog
		title: "Save file"
		fileMode: FileDialog.SaveFile

		onAccepted: {
			bufferCtl.filePath = selectedFile.toString()
			if(!bufferCtl.flush())
				console.log("Failed to save " + selectedFile)
		}
	}

	ColumnLayout {
		anchors.fill: parent

		TitleBar { id: titleBar }

		// the text input box
		Rectangle {
			Layout.fillWidth: true
			Layout.fillHeight: true

			Flickable {
				anchors.fill: parent
				contentWidth: width
				contentHeight: bufferText.implicitHeight
				clip: true

				TextEdit {
					id: bufferText
					anchors.fill: parent

					// focused TextEdit gives us the blinking caret
					focus: true
					cursorPosition: bufferCtl.pos

					wrapMode: Text.WordWrap
					font.pixelSize: 12
					color: "black"

					text: bufferCtl.contents

					// key handling (pass to C++ backend)
					Keys.onPressed: (event) => {
						const mods = event.modifiers
						if(mods & Qt.ControlModifier) {
							switch(event.key) {
								// all CTRL + ... key events go here
								case Qt.Key_S:
									// save (or save as) file
									if(bufferCtl.fileOpen() && !(mods & Qt.ShiftModifier))
										bufferCtl.flush()
									else saveFileDialog.open()
									break
								case Qt.Key_O:
									// open file
									openFileDialog.open()
									break
							}
							event.accepted = true
							return
						}
						switch(event.key) {
							case Qt.Key_Return: bufferCtl.insert("\n"); break
							case Qt.Key_Left: bufferCtl.seek(-1); break
							case Qt.Key_Right: bufferCtl.seek(1); break
							case Qt.Key_Down:
								var x = bufferCtl.getX();
								var y = bufferCtl.getY();
								bufferCtl.move(x, y + 1)
								break
							case Qt.Key_Up:
								var x = bufferCtl.getX();
								var y = bufferCtl.getY();
								bufferCtl.move(x, y - 1)
								break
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
				ScrollBar.vertical: ScrollBar { }
			}
		}
	}
}
