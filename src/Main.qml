import QtQuick
import QtQuick.Layouts
import "."

Window {
    width: 640
    height: 480
    visible: true
    title: Application.name

	RowLayout {
		anchors.fill: parent

		TitleBar { id: titleBar }	
	}
}
