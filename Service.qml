import QtQuick
import Quickshell
import Quickshell.Io

// File Converter adds Convert To to the right-click menu of Files (Folio).
// Folio reads its plugins from ~/.local/share/folio/plugins, not from Omarchy's
// plugin folder, so this service copies the plugin's folio/file-converter/ folder there when
// it starts. When it stops, bin/folio-plugin removes that copy if File
// Converter was disabled, and keeps it if the shell was only reloading or
// quitting. No user config file is touched.
Item {
  id: root

  // Injected by omarchy-shell.
  property var shell: null

  function localPath(relative) {
    return decodeURIComponent(Qt.resolvedUrl(relative).toString().replace(/^file:\/\//, ""))
  }

  readonly property string tool: localPath("bin/folio-plugin")
  readonly property string folioPlugin: localPath("folio/file-converter")

  Process {
    id: installer
    command: [root.tool, "install", root.folioPlugin]
    stderr: StdioCollector {
      onStreamFinished: {
        if (text.trim() !== "") console.warn("file-converter:", text.trim())
      }
    }
  }

  Component.onCompleted: installer.running = true
  Component.onDestruction: Quickshell.execDetached([root.tool, "remove"])
}
