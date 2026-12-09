import QtQml
import Quickshell.Io

QtObject {
  required property url directory
  readonly property FileView catalog: FileView {
    path: directory + "/en.json"
    blockLoading: true
  }
  readonly property var messages: JSON.parse(catalog.text() || "{}")
  function t(key: string): string { return messages[key] ?? key }
}
