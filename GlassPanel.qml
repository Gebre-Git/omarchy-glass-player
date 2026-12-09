import qs.Ui
import Quickshell.Wayland

KeyboardPanel {
  required property string glassNamespace
  WlrLayershell.namespace: glassNamespace
}
