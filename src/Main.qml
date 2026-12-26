import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Dialogs
import "."

Window {
	width: 640
	height: 480
	visible: true
	readonly property string unsavedTitle: bufferCtl.modified ? " (unsaved)" : ""
	title: bufferCtl.filePath !== "" ? bufferCtl.filePath + unsavedTitle
		: "Fast Editor" + unsavedTitle

	color: "#1e1e1e"

	// load "path" into the buffer
	function openFile(path) {
		bufferCtl.filePath = path
		if(!bufferCtl.read())
			console.log("File path " + path + " unreadable?")
	}

	// open "path", asking to save first if the buffer has unsaved changes
	function requestOpen(path) {
		if(bufferCtl.isModified()) {
			saveDialog.toOpen = path
			saveDialog.open()
		} else openFile(path)
	}

	FileDialog {
		id: openFileDialog
		title: "Open a text file"

		onAccepted: requestOpen(selectedFile.toString())
	}
	FileDialog {
		id: saveFileDialog
		title: "Save as ..."
		fileMode: FileDialog.SaveFile

		// file to open after a successful save (set by saveDialog)
		property string pendingOpen: ""

		onAccepted: {
			bufferCtl.filePath = selectedFile.toString()
			if(!bufferCtl.flush()) {
				console.log("Failed to save " + selectedFile)
				pendingOpen = ""
				return
			}
			if(pendingOpen !== "") {
				const target = pendingOpen
				pendingOpen = ""
				openFile(target)
			}
		}
		onRejected: pendingOpen = ""
	}

	ColumnLayout {
		anchors.fill: parent
		TitleBar { id: titleBar }

		// the text input box
		Rectangle {
			id: textRect
			Layout.fillWidth: true
			Layout.fillHeight: true
			gradient: Gradient {
				GradientStop { position: 0.0; color: "#1f1f1f" }
				GradientStop { position: 1.0; color: "#181818" }
			}
			// prompt the user to save changes
			MessageDialog {
				id: saveDialog

				title: "Save changes?"
				text: "Would you like to save any unsaved changes?"
				buttons: MessageDialog.Yes | MessageDialog.No

				property string toOpen: ""

				onButtonClicked: function(btn, role) {
					if(toOpen === "") return
					const target = toOpen
					toOpen = ""
					if(btn === MessageDialog.Yes) {
						// no file open yet: ask for a path, then open target
						if(bufferCtl.filePath === "") {
							saveFileDialog.pendingOpen = target
							saveFileDialog.open()
						} else if(bufferCtl.flush()) {
							openFile(target)
						}
					} else {
						// discard changes and open target
						openFile(target)
					}
				}
				onRejected: toOpen = ""
			}

			// file drag/drop
			DropArea {
				id: fileDrop
				anchors.fill: parent
				z: 1

				onDropped: (drop) => {
					console.log("DROP")
					if(!drop.hasUrls || drop.urls.length === 0)
						return

					// drop.urls holds QML url objects; only local files are files
					const fileUrl = drop.urls[0].toString()
					if(!fileUrl.startsWith("file:"))
						return
					drop.acceptProposedAction()

					requestOpen(fileUrl)
				}
			}
			Flickable {
				id: textFlick
				anchors.fill: parent
				height: parent.height
				contentWidth: width
				contentHeight: bufferText.implicitHeight
				clip: true

				TextEdit {
					id: bufferText
					anchors.fill: parent
					anchors.bottom: parent.bottom
					anchors.leftMargin: 4
					height: parent.height

					focus: true
					cursorPosition: bufferCtl.pos
					selectByMouse: true

					wrapMode: Text.WordWrap
					font.pixelSize: 12
					color: "#d4d4d4"
					selectionColor: "#264f78"
					selectedTextColor: "#ffffff"

					text: bufferCtl.contents

					// how far to scroll the screen
					readonly property int jumpSize: bufferText.cursorRectangle.height 

					// ensure cursor is ALWAYS visible
					onCursorRectangleChanged: {
						const textRect = bufferText.cursorRectangle
						if(textRect.y < textFlick.contentY) {
							// if not out of bounds, scroll when
							// cursor goes off the screen
							if(textFlick.contentY - jumpSize < 0)
								textFlick.contentY = 0
							else textFlick.contentY -= jumpSize
						} else if(textRect.y + textRect.height >
								textFlick.contentY + textFlick.height) {
							// there are no bounds upwards I don't think,
							// except maybe an overflow, but seems pretty unlikely
							textFlick.contentY += jumpSize
						}
					}
					// handles click -> position seeking
					TapHandler {
						onTapped: (eventPoint) => {
							// seek bufferctl position on clicks
							const clicked = bufferText.positionAt(eventPoint.position.x, eventPoint.position.y)
							console.log("clicked: " + clicked)
							if(clicked >= 0)
								bufferCtl.seek(clicked - bufferCtl.pos)
							bufferText.focus = true
						}
					}

					// selection helpers
					function hasSelection() {
						return selectionStart !== selectionEnd
					}
					function selMin() { return Math.min(selectionStart, selectionEnd) }
					function selMax() { return Math.max(selectionStart, selectionEnd) }

					function deleteSelection() {
						if(!hasSelection()) return false
						const start = selMin()
						const end = selMax()
						bufferCtl.removeRange(start, end - start)
						bufferCtl.pos = start
						deselect()
						return true
					}

					function insertText(t) {
						deleteSelection()
						bufferCtl.insert(t)
						deselect()
					}

					function copySelection() {
						if(!hasSelection()) return false
						bufferCtl.copyToClipboard(selectedText)
						return true
					}

					function cutSelection() {
						if(!copySelection()) return false
						deleteSelection()
						return true
					}

					function pasteClipboard() {
						const t = bufferCtl.clipboardText()
						if(t.length === 0) return
						insertText(t)
					}

					function selectionAnchor() {
						if(!hasSelection()) return bufferCtl.pos
						return (cursorPosition === selMin()) ? selMax() : selMin()
					}

					function syncPosToCursor() {
						if(hasSelection() && bufferCtl.pos !== cursorPosition)
							bufferCtl.pos = cursorPosition
					}

					function extendSelection(delta) {
						const anchor = selectionAnchor()
						syncPosToCursor()
						bufferCtl.seek(delta)
						const target = bufferCtl.pos
						if(anchor === target) deselect()
						else select(anchor, target)
					}

					function extendVertical(dir) {
						const anchor = selectionAnchor()
						syncPosToCursor()
						bufferCtl.move(bufferCtl.getX(), bufferCtl.getY() + dir)
						const target = bufferCtl.pos

						if(anchor === target) deselect()
						else select(anchor, target)
						bufferText.focus = true
					}

					// key handling (pass to C++ backend)
					Keys.onPressed: (event) => {
						const mods = event.modifiers
						const shift = mods & Qt.ShiftModifier
						if(mods & Qt.ControlModifier) {
							switch(event.key) {
								case Qt.Key_S:
									if(bufferCtl.fileOpen() && !shift)
										bufferCtl.flush()
									else saveFileDialog.open()
									break
								case Qt.Key_O:
									openFileDialog.open()
									break
								case Qt.Key_A:
									selectAll()
									bufferCtl.pos = cursorPosition
									break
								case Qt.Key_C:
									copySelection()
									break
								case Qt.Key_X:
									cutSelection()
									break
								case Qt.Key_V:
									pasteClipboard()
									break
							}
							event.accepted = true
							return
						}
						switch(event.key) {
							case Qt.Key_Return: insertText("\n"); break
							case Qt.Key_Left:
								if(hasSelection()) {
									bufferCtl.pos = selMin()
									deselect()
								} else bufferCtl.seek(-1)
								break
							case Qt.Key_Right:
								if(hasSelection()) {
									bufferCtl.pos = selMax()
									deselect()
								} else bufferCtl.seek(1)
								break
							case Qt.Key_Down:
								if(hasSelection()) {
									bufferCtl.pos = selMin()
									deselect()
								}
								bufferCtl.move(bufferCtl.getX(), bufferCtl.getY() + 1)
								break
							case Qt.Key_Up:
								if(hasSelection()) {
									bufferCtl.pos = selMin()
									deselect()
								}
								bufferCtl.move(bufferCtl.getX(), bufferCtl.getY() - 1)
								break
							case Qt.Key_Backspace:
								if(!deleteSelection()) bufferCtl.removeChar()
								break
							case Qt.Key_Delete:
								if(!deleteSelection()) {
									if(bufferCtl.seek(1)) bufferCtl.removeChar()
								}
								break
							default:
								if(event.text.length == 1) insertText(event.text)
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
