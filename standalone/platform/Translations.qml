import QtQml
import Quickshell.Io

QtObject {
  id: strings
  required property url directory
  readonly property FileView catalog: FileView {
    path: strings.directory + "/en.json"
    blockLoading: true
  }
  readonly property var messages: JSON.parse(catalog.text() || "{}")
  function t(key: string): string { return messages[key] ?? key }
}
