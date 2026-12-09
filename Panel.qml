import QtQuick
import Quickshell
import Quickshell.Io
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
  readonly property string pluginDir: String(Qt.resolvedUrl(".")).replace(/^file:\/\//, "").replace(/\/+$/, "")
  readonly property bool notificationsOn: setting("notifications", "on") !== "off"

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

  // Left click: show Lumo, or hide it when it's the focused window.
  function openLumo() {
    if (!installed) {
      root.open()
      return
    }
    if (lumoFocused) {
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
  Component.onCompleted: probe()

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
    tooltipText: root.installed ? strings.t("tooltip.open") : strings.t("tooltip.install")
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
