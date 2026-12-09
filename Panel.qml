import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// OmaLumo: a bar icon for Proton's Lumo desktop app.
//
// Left click opens Lumo, or hides it when it already has focus (closing its
// window sends Lumo to its tray, it keeps running). Right click opens a card
// with the install state and the install or update button.
//
// The app itself is Proton's own build, installed as the omalumo-lumo
// package from pkg/PKGBUILD. This file never downloads anything: installing
// runs pkg/install.sh in a floating terminal, where makepkg and pacman do
// the work in plain sight.
Panel {
  id: root
  moduleName: "io.github.grichard99.omalumo"
  ipcTarget: "io.github.grichard99.omalumo"
  manageIpc: false

  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  // Lumo's window app ids: the binary's class, and its desktop file name.
  readonly property var lumoAppIds: ["lumo-desktop", "lumo"]
  readonly property string pluginDir: decodeURIComponent(String(Qt.resolvedUrl("."))).replace(/^file:\/\//, "").replace(/\/+$/, "")
  readonly property bool notificationsOn: setting("notifications", "on") !== "off"
  readonly property bool overlayOn: setting("windowMode", "overlay") !== "tiled"
  readonly property bool keybindOn: setting("keybind", "on") !== "off"
  // OmaLumo 0.1.0's window listener is still loaded in Hyprland (see
  // legacyCheck below). Cleared by the next config reload.
  property bool legacyHelper: false

  // What pacman has: our package, or the AUR's repack of the same app.
  property bool probed: false
  property string installedVersion: ""   // omalumo-lumo, "0.5.11-1"
  property string aurVersion: ""         // lumo-bin, when that is what's installed
  property bool installing: false

  // What this copy of OmaLumo pins, read from pkg/PKGBUILD.
  readonly property string pinnedVersion: pkgField("pkgver")
  readonly property string pinnedRelease: pkgField("pkgrel")
  readonly property string pinnedFull: pinnedVersion !== "" ? pinnedVersion + "-" + (pinnedRelease || "1") : ""

  readonly property bool installed: installedVersion !== "" || aurVersion !== ""
  readonly property bool ours: installedVersion !== ""
  readonly property bool updateReady: ours && pinnedFull !== "" && compareVersions(installedVersion, pinnedFull) < 0

  // Whether Lumo's window is on screen, and whether it has focus.
  readonly property var lumoWindow: findLumoWindow(ToplevelManager.toplevels.values)
  readonly property bool lumoOpen: lumoWindow !== null
  readonly property bool lumoFocused: lumoWindow !== null && lumoWindow.activated

  // When Lumo last lost focus. Moving the pointer from the centered popup up
  // to the bar crosses whatever window is behind it, and focus follows the
  // mouse there, so by the click Lumo has just lost focus. A click within a
  // moment of that still counts as "Lumo was in front".
  property real lumoBlurredAt: 0
  readonly property int recentFocusMs: 2000
  onLumoFocusedChanged: if (!lumoFocused) lumoBlurredAt = Date.now()

  Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  function pkgField(name) {
    var match = new RegExp("^" + name + "=([0-9]+(?:\\.[0-9]+)*)$", "m").exec(pkgbuildFile.text())
    return match ? match[1] : ""
  }

  // pacman versions here are always digits and dots, then -pkgrel.
  function compareVersions(a, b) {
    var pa = String(a).split(/[.-]/).map(Number)
    var pb = String(b).split(/[.-]/).map(Number)
    for (var i = 0; i < Math.max(pa.length, pb.length); i++) {
      var x = pa[i] || 0, y = pb[i] || 0
      if (x !== y) return x < y ? -1 : 1
    }
    return 0
  }

  function findLumoWindow(toplevels) {
    for (var i = 0; i < toplevels.length; i++) {
      var win = toplevels[i]
      if (!win.parent && lumoAppIds.indexOf(String(win.appId).toLowerCase()) >= 0) return win
    }
    return null
  }

  function shellQuote(text) {
    return "'" + String(text).replace(/'/g, "'\\''") + "'"
  }

  function probe() {
    if (pacmanQuery.running) return
    pacmanQuery.running = true
  }

  // Left click. As an overlay (the default), overlay.lua decides: start
  // Lumo, slide its overlay in, or slide it back out. As a normal window:
  // show Lumo, or hide it when it's in front (focused, or was until the
  // pointer travelled to the bar).
  function openLumo() {
    if (!installed) {
      root.open()
      return
    }
    if (overlayOn) {
      runOverlay("_G.omalumo_setup(" + overlayGeometry() + ") _G.omalumo_toggle()")
      return
    }
    if (lumoOpen && (lumoFocused || Date.now() - lumoBlurredAt < recentFocusMs)) {
      lumoWindow.close()
      return
    }
    if (lumoOpen) {
      lumoWindow.activate()
      return
    }
    // Lumo runs one copy: launching again while it sits in the tray brings
    // its window back.
    Util.execArgv(["uwsm-app", "--", "gtk-launch", "lumo.desktop"])
  }

  // Loads overlay.lua into Hyprland, then runs `call`. The file is wrapped in
  // do ... end because hyprctl would read its leading "--" comment as a flag.
  // `call` is built here from fixed text and numbers only.
  function runOverlay(call) {
    Util.execArgv(["bash", "-c",
      'hyprctl eval "do\n$(cat "$1")\nend" >/dev/null && hyprctl eval "$2" >/dev/null',
      "omalumo-overlay", pluginDir + "/overlay.lua", call])
  }

  // The overlay's size and place: centered in the space the bar leaves,
  // shifted half the bar's thickness away from whichever edge it's on.
  function overlayGeometry() {
    var pos = root.bar && root.bar.position ? String(root.bar.position) : "top"
    var barWindow = button.QsWindow.window
    var thick = Math.round(barWindow ? (pos === "left" || pos === "right" ? barWindow.width : barWindow.height) : 26)
    // Lumo draws its GTK title bar above the area it reports to Hyprland,
    // so its visible top sits this far above the position Hyprland gives it.
    var titleBar = 32
    var dx = pos === "left" ? Math.round(thick / 2) : pos === "right" ? -Math.round(thick / 2) : 0
    var dy = Math.round(titleBar / 2) + (pos === "top" ? Math.round(thick / 2) : pos === "bottom" ? -Math.round(thick / 2) : 0)
    return '{ x = "(monitor_w*0.5-window_w*0.5+(' + dx + '))", '
         + 'y = "(monitor_h*0.5-window_h*0.5+(' + dy + '))", '
         + 'w = "(monitor_w*0.55)", h = "(monitor_h*0.72)" }'
  }

  onOverlayOnChanged: if (!overlayOn) runOverlay("_G.omalumo_off()")

  // Super+Shift+L, unless something else already has it. Applied when the
  // plugin loads and again after every Hyprland config reload, which clears
  // everything added at runtime (themes and toggles reload it).
  function applyKeybind() {
    if (!keybindOn) {
      runOverlay("_G.omalumo_unbind()")
      return
    }
    Util.execArgv(["bash", "-c",
      'taken=false; hyprctl binds -j | jq -e "$2" >/dev/null && taken=true; '
      + 'hyprctl eval "do\n$(cat "$1")\nend" >/dev/null && hyprctl eval "_G.omalumo_bind($taken)" >/dev/null',
      "omalumo-keybind", pluginDir + "/overlay.lua",
      'any(.[]; .modmask == 65 and (.key | ascii_downcase) == "l")'])
  }

  onKeybindOnChanged: applyKeybind()

  // The card's switches. Keys and values are fixed strings from this file.
  function saveSetting(key, value) {
    Util.execArgv(["omarchy", "bar", "set", moduleName, key, value])
  }

  Connections {
    target: Hyprland
    function onRawEvent(event) {
      if (event && String(event.name) === "configreloaded") {
        root.legacyHelper = false
        root.applyKeybind()
      }
    }
  }

  // The card's window buttons, aimed at Lumo's window by class so they work
  // whatever has focus. Fixed strings only.
  function windowAction(kind) {
    var target = 'window = "class:^lumo-desktop$"'
    var dispatch = kind === "fullscreen"
      ? 'hl.dsp.window.fullscreen({ mode = "fullscreen", ' + target + ' })'
      : 'hl.dsp.window.float({ action = "toggle", ' + target + ' })'
    root.close()
    Util.execArgv(["hyprctl", "dispatch", dispatch])
    if (lumoWindow) lumoWindow.activate()
  }

  function runInstall() {
    root.close()
    root.installing = true
    installWatch.restart()
    Util.execArgv(["omarchy-launch-floating-terminal-with-presentation",
                   "bash " + shellQuote(pluginDir + "/pkg/install.sh")])
  }

  // Once per pinned version: remembered in a state file so a shell restart
  // doesn't repeat it.
  function notifyUpdateReady() {
    if (!notificationsOn || !/^[0-9.]+-[0-9]+$/.test(pinnedFull)) return
    Util.execArgv(["bash", "-c",
      'f="${XDG_STATE_HOME:-$HOME/.local/state}/omalumo/notified-version"; '
      + '[[ $(cat "$f" 2>/dev/null) == "$1" ]] && exit 0; '
      + 'mkdir -p "${f%/*}" && printf "%s\\n" "$1" > "$f" && notify-send -a OmaLumo "$2" "$3"',
      "omalumo-notify", pinnedFull,
      strings.t("notify.update.title").arg(pinnedVersion), strings.t("notify.update.body")])
  }

  readonly property string statusText: {
    if (installing) return strings.t("status.installing")
    if (!probed) return strings.t("status.checking")
    if (!installed) return strings.t("status.notInstalled")
    if (!ours) return strings.t("status.aur").arg(aurVersion)
    if (updateReady) return strings.t("status.update").arg(installedVersion).arg(pinnedFull)
    return (lumoOpen ? strings.t("status.running") : strings.t("status.installed")).arg(installedVersion)
  }

  onUpdateReadyChanged: if (updateReady) notifyUpdateReady()
  onOpenedChanged: if (opened) probe()
  // Startup waits a moment before binding, so the cleanup below from a
  // previous copy of this widget (a plugin reload) always runs first.
  Component.onCompleted: { probe(); bindDelay.start() }

  Timer { id: bindDelay; interval: 800; onTriggered: legacyCheck.running = true }

  // OmaLumo 0.1.0 registered its window listener without keeping a handle,
  // marked only by _G.omalumo_listening, and only a Hyprland config reload
  // can remove it. OmaLumo never reloads on its own, because a reload also
  // resets other tools' runtime-only Hyprland changes. Until the user's next
  // reload, the old listener keeps doing its job (this version doesn't add a
  // second one), and the card offers "Finish update" to reload now.
  Process {
    id: legacyCheck
    command: ["bash", "-c",
      '[ "$(hyprctl repl "return tostring(_G.omalumo_listening ~= nil)")" = "true" ]']
    onExited: function(exitCode) {
      root.legacyHelper = exitCode === 0
      root.applyKeybind()
    }
  }

  // Disabling or removing the plugin takes its listener, shortcut and popup
  // rule out of Hyprland and puts the overlay away, so nothing of OmaLumo is
  // left behind acting on windows.
  Component.onDestruction: {
    Util.execArgv(["hyprctl", "eval",
      "if _G.omalumo_shutdown then _G.omalumo_shutdown() end"])
  }

  FileView {
    id: pkgbuildFile
    path: root.pluginDir + "/pkg/PKGBUILD"
    watchChanges: true
    onFileChanged: { reload(); root.probe() }
  }

  // `pacman -Q a b` prints the installed ones and exits 1 if any is missing.
  Process {
    id: pacmanQuery
    command: ["pacman", "-Q", "omalumo-lumo", "lumo-bin"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        var ours = "", aur = ""
        String(text || "").split("\n").forEach(function(line) {
          var m = /^(omalumo-lumo|lumo-bin) ([0-9][0-9A-Za-z.:+_-]{0,40})$/.exec(line.trim())
          if (!m) return
          if (m[1] === "omalumo-lumo") ours = m[2]
          else aur = m[2]
        })
        root.installedVersion = ours
        root.aurVersion = ours === "" ? aur : ""
        root.probed = true
        if (root.installing && ours !== "" && root.compareVersions(ours, root.pinnedFull) >= 0) {
          root.installing = false
          installWatch.stop()
        }
      }
    }
  }

  // While the install terminal is open: look again every few seconds, for
  // up to ten minutes, then give up quietly.
  Timer {
    id: installWatch
    interval: 3000
    repeat: true
    property int ticks: 0
    onRunningChanged: if (running) ticks = 0
    onTriggered: {
      ticks += 1
      root.probe()
      if (ticks > 200) {
        stop()
        root.installing = false
      }
    }
  }

  ShellIpc {
    target: root.ipcTarget
    function open(): void { root.open() }
    function close(): void { root.close() }
    function toggle(): void { root.toggle() }
    // For a keybind: show or hide Lumo itself.
    function lumo(): void { root.openLumo() }
  }

  BarIconButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: "\u{F011B}"
    active: root.updateReady
    tooltipText: !root.installed
      ? (root.keybindOn ? strings.t("tooltip.install.keybind") : strings.t("tooltip.install"))
      : root.keybindOn ? strings.t("tooltip.open.keybind") : strings.t("tooltip.open")
    onPressed: function(buttonCode) {
      if (buttonCode === Qt.RightButton) root.toggle()
      else root.openLumo()
    }
  }

  KeyboardPanel {
    id: panel
    anchorItem: button
    owner: root
    bar: root.bar
    open: root.opened
    focusTarget: card
    contentWidth: panel.fittedContentWidth(Style.space(320))
    contentHeight: panel.fittedContentHeight(column.implicitHeight)

    FocusScope {
      id: card
      anchors.fill: parent
      Keys.onPressed: function(event) {
        if (event.key === Qt.Key_Escape) {
          root.close()
          event.accepted = true
        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
          primary.clicked()
          event.accepted = true
        }
      }

      Column {
        id: column
        width: parent.width
        spacing: Style.space(14)

        PanelHero {
          title: strings.t("title")
          meta: root.statusText
          foreground: Commons.Color.popups.text
          iconComponent: Component {
            Text {
              textFormat: Text.PlainText
              text: "\u{F011B}"
              color: Commons.Color.accent
              font.family: Style.font.family
              font.pixelSize: Style.font.display
            }
          }
        }

        Button {
          id: primary
          width: parent.width
          bordered: true
          focusable: true
          enabled: !root.installing && root.probed
          iconText: !root.installed ? "\u{F01DA}" : root.updateReady ? "\u{F06B0}" : "\u{F03CC}"
          text: !root.installed ? strings.t("action.install")
              : !root.ours ? strings.t("action.switch")
              : root.updateReady ? strings.t("action.update").arg(root.pinnedVersion)
              : root.lumoFocused ? strings.t("action.hide")
              : strings.t("action.open")
          onClicked: {
            if (!root.installed || !root.ours || root.updateReady) root.runInstall()
            else { root.close(); root.openLumo() }
          }
        }

        Button {
          width: parent.width
          bordered: true
          focusable: true
          visible: root.installed && (!root.ours || root.updateReady)
          iconText: "\u{F03CC}"
          text: strings.t("action.open")
          onClicked: { root.close(); root.openLumo() }
        }

        // Once Lumo is on screen: make it full screen, or swap between the
        // popup and a normal tile. Super+F and Super+T do the same.
        Row {
          id: windowRow
          width: parent.width
          spacing: Style.space(8)
          visible: root.lumoOpen

          Button {
            width: (windowRow.width - windowRow.spacing) / 2
            bordered: true
            focusable: true
            iconText: "\u{F0293}"
            text: strings.t("action.fullscreen")
            tooltipText: "Super + F"
            onClicked: root.windowAction("fullscreen")
          }

          Button {
            width: (windowRow.width - windowRow.spacing) / 2
            bordered: true
            focusable: true
            iconText: "\u{F0BCC}"
            text: strings.t("action.tile")
            tooltipText: "Super + T"
            onClicked: root.windowAction("tile")
          }
        }

        // Updating from 0.1.0: the user decides when Hyprland reloads.
        Button {
          width: parent.width
          visible: root.legacyHelper
          bordered: true
          focusable: true
          iconText: "\u{F0450}"
          text: strings.t("action.finishUpdate")
          onClicked: Util.execArgv(["hyprctl", "reload"])
        }

        Text {
          width: parent.width
          visible: root.legacyHelper
          textFormat: Text.PlainText
          wrapMode: Text.WordWrap
          text: strings.t("note.legacy")
          color: Qt.darker(Commons.Color.popups.text, 1.5)
          font.family: Style.font.family
          font.pixelSize: Style.font.caption
        }

        PanelSeparator {
          width: parent.width
          foreground: Commons.Color.popups.text
        }

        // The widget's settings, here because Omarchy has no screen for a
        // bar widget's options. Each writes through `omarchy bar set`, and the
        // change applies live.
        Toggle {
          width: parent.width
          label: strings.t("setting.overlay")
          description: strings.t("setting.overlay.description")
          checked: root.overlayOn
          onClicked: root.saveSetting("windowMode", root.overlayOn ? "tiled" : "overlay")
        }

        Toggle {
          width: parent.width
          label: strings.t("setting.keybind")
          description: strings.t("setting.keybind.description")
          checked: root.keybindOn
          onClicked: root.saveSetting("keybind", root.keybindOn ? "off" : "on")
        }

        Toggle {
          width: parent.width
          label: strings.t("setting.notifications")
          description: strings.t("setting.notifications.description")
          checked: root.notificationsOn
          onClicked: root.saveSetting("notifications", root.notificationsOn ? "off" : "on")
        }

        Text {
          width: parent.width
          textFormat: Text.PlainText
          wrapMode: Text.WordWrap
          text: root.installed && !root.ours ? strings.t("note.aur") : strings.t("note.official")
          color: Qt.darker(Commons.Color.popups.text, 1.5)
          font.family: Style.font.family
          font.pixelSize: Style.font.caption
        }
      }
    }
  }
}
