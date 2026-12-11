import QtQuick
import Quickshell.Io

// Bounded helper process so no probe can stall the shell forever.
Process {
  id: root
  property int timeoutMs: 6000

  property Timer watchdog: Timer {
    interval: root.timeoutMs
    running: root.running
    onTriggered: root.signal(15)
  }
}
