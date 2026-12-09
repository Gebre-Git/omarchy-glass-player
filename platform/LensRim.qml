import qs.Commons
import qs.Ui

BorderOverlay {
    id: root
    required property bool lit
    required property bool keyboardFocus
    borderSpec: {
      const colors = [root.lit || root.keyboardFocus ? "#f0f7fbff" : "#c8f7fbff",
                      "#2ceaf3ff", "#00eaf3ff", "#00eaf3ff", "#23eaf3ff", root.keyboardFocus ? "#c2eaf3ff" : "#86eaf3ff"]
      const rim = Border.flat(colors[0], 1)
      rim.gradient = { colors: colors, angle: 90, enabled: true }
      return rim
    }
  }
