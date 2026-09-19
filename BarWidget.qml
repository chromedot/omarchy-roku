import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Ui

// Roku remote: a bar icon that opens a popup remote. Every button fires a
// request at the Roku's External Control Protocol (http://<host>:8060), which
// needs no pairing on the local network. Rokus on the local network are found
// by roku.sh, and the chosen one is remembered in a state file that roku.sh
// also reads, so keybindings follow the dropdown.
BarWidget {
  id: root
  moduleName: "amorey.roku"

  property bool popupOpen: false

  readonly property string script: Qt.resolvedUrl("roku.sh").toString().replace(/^file:\/\//, "")
  readonly property string stateFile: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/omarchy/amorey.roku/host"

  // [{ value: ip, label: name }] from the last discovery run.
  property var rokus: []
  property bool discovering: false
  property string savedHost: ""

  // Saved choice first, then the optional host setting, then whatever was found.
  readonly property string host: savedHost !== "" ? savedHost
    : setting("host", "") !== "" ? setting("host", "")
    : rokus.length > 0 ? rokus[0].value : ""

  readonly property var hostOptions: {
    var options = rokus.slice()
    if (host !== "" && !options.some(function(o) { return o.value === host }))
      options.push({ value: host, label: setting("name", host) + " (not found)" })
    return options
  }

  readonly property string deviceName: {
    for (var i = 0; i < rokus.length; i++)
      if (rokus[i].value === host) return rokus[i].label
    return setting("name", host !== "" ? host : "Roku")
  }

  readonly property color foreground: bar ? bar.foreground : Color.foreground
  readonly property string fontFamily: bar ? bar.fontFamily : Style.font.family

  // D-pad fill: blank follows the theme like every other control; "roku",
  // "theme" (accent), or #rrggbb in the dpadColor setting fill it solid.
  readonly property string dpadSetting: String(setting("dpadColor", "")).trim()
  readonly property string dpadFill: dpadSetting === "roku" ? "#3b3190"
    : dpadSetting === "theme" ? "theme"
    : /^#[0-9a-fA-F]{6}$/.test(dpadSetting) ? dpadSetting : ""
  readonly property color dpadSolidColor: dpadFill === "theme" ? Color.accent
    : dpadFill !== "" ? dpadFill : "transparent"
  readonly property real dpadTile: Style.space(30)
  readonly property real dpadGap: Style.space(4)

  // Shape contract for the bar's popout coordinator and shell summon routing.
  readonly property bool opened: popupOpen
  function open() { popupOpen = true }
  function close() { popupOpen = false }
  function toggle() { popupOpen = !popupOpen }

  onPopupOpenChanged: if (popupOpen) discover()
  Component.onCompleted: discover()

  function discover() {
    if (!discoverProcess.running) discoverProcess.running = true
  }

  function applyDiscovery(output) {
    var found = []
    output.split("\n").forEach(function(line) {
      var parts = line.split("\t")
      if (parts.length === 2 && parts[0] !== "") found.push({ value: parts[0], label: parts[1] })
    })
    rokus = found
    // First run: remember a Roku so keybindings have something to talk to.
    if (savedHost === "" && host !== "") select(host)
  }

  function select(ip) {
    savedHost = ip
    Quickshell.execDetached(["bash", script, "select", ip])
  }

  Process {
    id: discoverProcess
    command: ["bash", root.script, "discover"]
    onRunningChanged: root.discovering = running
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.applyDiscovery(text)
    }
  }

  // Picks up selections made from another monitor's bar or from roku.sh.
  FileView {
    path: root.stateFile
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
    onLoaded: {
      var saved = text().trim()
      if (saved !== "") root.savedHost = saved
    }
  }

  // argv form, no shell involved, so the host setting never needs quoting.
  function ecp(path) {
    if (host === "") return
    Quickshell.execDetached(["curl", "-s", "-o", "/dev/null", "-m", "2", "-d", "", "http://" + host + ":8060/" + path])
  }
  function key(name) { ecp("keypress/" + name) }

  // Dropdown exposes no font style, so give the text inside its trigger a
  // softened wordmark look: bold, tight, slightly dimmed, no slant (skipping
  // its chevron glyph). If Dropdown changes shape this finds nothing to restyle.
  function wordmarkStyle(item) {
    for (var i = 0; i < item.children.length; i++) {
      var child = item.children[i]
      if (child.font !== undefined && child.text !== "󰅀") {
        child.font.bold = true
        child.font.letterSpacing = -1
        child.opacity = 0.85
      }
      wordmarkStyle(child)
    }
  }
  function launch(appId) { ecp("launch/" + appId) }

  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  BarIconButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: "󰑔"
    tooltipText: root.popupOpen ? "" : root.deviceName

    onPressed: function(b) {
      if (b === Qt.RightButton) root.key("Play")
      else if (b === Qt.MiddleButton) root.key("Home")
      else root.toggle()
    }
    onWheelMoved: function(delta) { root.key(delta > 0 ? "VolumeUp" : "VolumeDown") }
  }

  // One D-pad tile in the shell's own control outline. Hovering lights it up
  // in the theme accent.
  component DpadKey: BorderSurface {
    property string keyName: ""
    property string glyph: ""
    property bool round: false
    width: root.dpadTile
    height: root.dpadTile
    radius: round ? width / 2 : Math.round(root.dpadTile * 0.3)
    color: root.dpadFill === ""
      ? (keyArea.pressed ? Style.pressedFillFor(Color.accent, Color.accent)
        : keyArea.containsMouse ? Qt.rgba(Color.accent.r, Color.accent.g, Color.accent.b, Style.hoverFillAlpha * 2)
        : Style.controlFill(false, false, root.foreground, Color.accent))
      : (keyArea.pressed ? Qt.darker(root.dpadSolidColor, 1.3)
        : keyArea.containsMouse ? Qt.lighter(root.dpadSolidColor, 1.15) : root.dpadSolidColor)
    borderSpec: keyArea.containsMouse
      ? Border.controlSpec("hover-cursor", Color.accent, Color.accent)
      : Border.controlSpec("normal", root.foreground, Color.accent)

    Text {
      anchors.centerIn: parent
      visible: parent.glyph !== ""
      text: parent.glyph
      color: root.foreground
      font.family: root.fontFamily
      font.pixelSize: Style.font.title
    }

    MouseArea {
      id: keyArea
      anchors.fill: parent
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      onClicked: root.key(parent.keyName)
    }
  }

  // One remote button: glyph (or label) that sends a keypress or launches an app.
  component RemoteKey: Button {
    property string keyName: ""
    property string appId: ""
    width: Style.space(36)
    iconSize: Style.font.title
    fontSize: Style.font.bodySmall
    foreground: root.foreground
    onClicked: appId !== "" ? root.launch(appId) : root.key(keyName)
  }

  PopupCard {
    id: popup
    anchorItem: root
    owner: root
    bar: root.bar
    open: root.popupOpen
    // contentWidth is the whole card, so leave room for its padding and border.
    contentWidth: popup.fittedContentWidth(remote.implicitWidth + popup.padding * 2
      + Border.left(popup.borderSpec) + Border.right(popup.borderSpec))
    contentHeight: popup.fittedContentHeight(remote.implicitHeight)

    Column {
      id: remote
      spacing: Style.space(10)

      Dropdown {
        anchors.horizontalCenter: parent.horizontalCenter
        width: body.width
        visible: root.hostOptions.length > 0
        showLabel: false
        value: root.host
        options: root.hostOptions
        foreground: root.foreground
        fontFamily: root.fontFamily
        onChanged: function(ip) { root.select(ip) }
        Component.onCompleted: root.wordmarkStyle(this)
      }

      Text {
        anchors.horizontalCenter: parent.horizontalCenter
        visible: root.hostOptions.length === 0
        text: root.discovering ? "Looking for Rokus…" : "No Roku found"
        color: root.foreground
        font.family: root.fontFamily
        font.pixelSize: Style.font.body
      }

      // The remote itself: a tall rounded body with a faint outline, laid out
      // like the physical Roku remote.
      Rectangle {
        id: body
        anchors.horizontalCenter: parent.horizontalCenter
        width: Math.max(dpadRow.width, apps.width) + Style.space(10)
        height: keys.implicitHeight + Style.space(48)
        radius: Style.space(56)
        color: Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, 0.03)
        border.width: 1
        border.color: Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, 0.18)

        Column {
          id: keys
          anchors.centerIn: parent
          spacing: Style.space(10)

          Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: Style.space(10)
            RemoteKey { width: Style.space(56); iconText: "󰁮"; keyName: "Back"; tooltipText: "Back" }
            RemoteKey { width: Style.space(56); iconText: "󰋜"; keyName: "Home"; tooltipText: "Home" }
          }

          // D-pad stays centered; volume sits on its right like the remote's side rocker.
          Item {
            id: dpadRow
            anchors.horizontalCenter: parent.horizontalCenter
            width: dpad.width + (volume.width + Style.space(4)) * 2
            height: dpad.height

            Grid {
              id: dpad
              anchors.centerIn: parent
              columns: 3
              spacing: root.dpadGap
              Item { width: root.dpadTile; height: root.dpadTile }
              DpadKey { keyName: "Up" }
              Item { width: root.dpadTile; height: root.dpadTile }
              DpadKey { keyName: "Left" }
              DpadKey { keyName: "Select"; round: true; glyph: "ok" }
              DpadKey { keyName: "Right" }
              Item { width: root.dpadTile; height: root.dpadTile }
              DpadKey { keyName: "Down" }
              Item { width: root.dpadTile; height: root.dpadTile }
            }

            Column {
              id: volume
              anchors.right: parent.right
              anchors.verticalCenter: parent.verticalCenter
              spacing: Style.space(6)
              RemoteKey { width: Style.space(34); iconText: "󰝝"; keyName: "VolumeUp"; tooltipText: "Volume up" }
              RemoteKey { width: Style.space(34); iconText: "󰝞"; keyName: "VolumeDown"; tooltipText: "Volume down" }
              // Extra gap sets mute apart from the volume rocker.
              Item { width: 1; height: Style.space(8) }
              RemoteKey { width: Style.space(34); iconText: "󰝟"; keyName: "VolumeMute"; tooltipText: "Mute" }
            }
          }

          Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: Style.space(6)
            RemoteKey { iconText: "󰑙"; keyName: "InstantReplay"; tooltipText: "Instant replay" }
            RemoteKey { iconText: "󰍉"; keyName: "Search"; tooltipText: "Search" }
            RemoteKey { iconText: "󰛄"; keyName: "Info"; tooltipText: "Options (*)" }
          }

          Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: Style.space(6)
            RemoteKey { iconText: "󰑟"; keyName: "Rev"; tooltipText: "Rewind" }
            RemoteKey { iconText: "󰐎"; keyName: "Play"; tooltipText: "Play/Pause" }
            RemoteKey { iconText: "󰈑"; keyName: "Fwd"; tooltipText: "Fast forward" }
          }

          Grid {
            id: apps
            anchors.horizontalCenter: parent.horizontalCenter
            columns: 2
            spacing: Style.space(4)
            // Grid sizes each column to its widest key, so labels stay packed.
            RemoteKey { width: implicitWidth; horizontalPadding: Style.space(4); iconText: "󰝆"; text: "Netflix"; appId: "12" }
            RemoteKey { width: implicitWidth; horizontalPadding: Style.space(4); iconText: "󰄚"; text: "Disney+"; appId: "291097" }
            RemoteKey { width: implicitWidth; horizontalPadding: Style.space(4); iconText: "󰀵"; text: "Apple TV"; appId: "551012" }
            RemoteKey { width: implicitWidth; horizontalPadding: Style.space(4); iconText: "󰔉"; text: "Paramount+"; appId: "31440" }
          }
        }
      }

      // The wordmark on the remote's tag, hanging just below the body.
      Text {
        anchors.horizontalCenter: parent.horizontalCenter
        text: "Roku"
        color: Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, 0.55)
        font.family: root.fontFamily
        font.pixelSize: Style.font.title
        font.bold: true
        font.italic: true
        font.letterSpacing: -1
      }
    }
  }
}
