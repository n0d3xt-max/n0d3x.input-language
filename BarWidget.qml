import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import qs.Ui
import qs.Commons
import "InputLanguageModel.js" as Model

BarWidget {
  id: root
  moduleName: "n0d3x.input-language"

  readonly property bool opened: panelLoader.item ? panelLoader.item.opened === true : false
  readonly property bool popoutSwitchClosing: panelLoader.item ? panelLoader.item.popoutSwitchClosing === true : false

  // --- live keyboard state -------------------------------------------------
  property string layoutDescription: ""
  property string keyboardName: ""
  property string typedKeyboardName: ""
  property int keyboardCount: 0
  property bool keyboardUnresolved: false
  // layout <-> description lookups from xkbcli, shared with the panel.
  property var xkbTable: ({ "byCode": {}, "byDescription": {} })
  // Layout list as Hyprland reports it on a typed keyboard ("us,ua").
  property string currentLayoutString: ""
  readonly property string layoutLabel: Model.shortLabel(
    root.layoutDescription, root.xkbTable.byDescription, root.currentLayoutString.split(",")[0])

  // --- downloaded languages ------------------------------------------------
  property var downloadedCodes: []
  readonly property var downloadedLanguages: Model.rowsForLayouts(
    root.downloadedCodes.slice().sort(), root.xkbTable)

  // --- user config (source of truth for the enabled set) -------------------
  property var enabledCodes: []
  property bool configLoaded: false
  readonly property var enabledLanguages: Model.rowsForLayouts(root.enabledCodes, root.xkbTable)
  readonly property string configPath: Quickshell.env("HOME")
    + "/.local/state/omarchy/plugins/n0d3x.input-language/config.json"

  property bool refreshPending: false
  property bool applyPending: false

  function isEnabled(code) {
    return root.enabledCodes.indexOf(code) !== -1
  }

  // --- switching -----------------------------------------------------------

  function cycleNext() {
    if (root.bar) root.bar.run("hyprctl switchxkblayout all next")
    refreshTimer.restart()
  }

  function cyclePrev() {
    if (root.bar) root.bar.run("hyprctl switchxkblayout all prev")
    refreshTimer.restart()
  }

  function switchTo(code) {
    var index = root.enabledCodes.indexOf(code)
    if (index >= 0 && root.bar) {
      root.bar.run("hyprctl switchxkblayout all " + index)
      refreshTimer.restart()
    }
  }

  // --- config + apply ------------------------------------------------------

  function refresh() {
    if (devicesProc.running) {
      root.refreshPending = true
      return
    }
    root.refreshPending = false
    devicesProc.running = true
  }

  // Push the enabled set into Hyprland only when the runtime differs, so a
  // shell restart keeps the layout the user was typing on.
  function applyConfig() {
    if (!root.configLoaded) return
    var joined = Model.joined(root.enabledCodes)
    if (joined === "") return
    if (joined === root.currentLayoutString) {
      root.applyPending = false
      return
    }
    if (applyProc.running) {
      root.applyPending = true
      return
    }
    applyProc.command = ["hyprctl", "eval",
      'hl.config({ input = { kb_layout = "' + joined + '" } })']
    applyProc.running = true
  }

  function setLanguageEnabled(code, on) {
    if (!root.configLoaded) return
    var list = root.enabledCodes.slice()
    var index = list.indexOf(code)
    if (on) {
      if (index < 0) {
        list.push(code)
        root.enabledCodes = list
        persistConfig(list)
      }
    } else {
      if (index < 0) return
      if (list.length <= 1) return // at least one language stays active
      list.splice(index, 1)
      root.enabledCodes = list
      persistConfig(list)
    }
  }

  function persistConfig(list) {
    root.applyConfig()
    configFile.setText(JSON.stringify({ "version": 1, "enabled": list }))
  }

  function loadConfig(text) {
    try {
      var payload = JSON.parse(String(text || ""))
      var list = payload && payload.enabled
      if (!Array.isArray(list)) throw new Error("bad shape")
      var valid = list.filter(function (code) {
        return typeof code === "string" && code.length > 0
      })
      if (valid.length === 0) throw new Error("empty")
      root.enabledCodes = valid
      root.configLoaded = true
      // Defer until a first devices reading settles currentLayoutString, so a
      // config that already matches keeps the active layout index.
      Qt.callLater(root.applyConfig)
      return
    } catch (error) {
      root.initConfig()
    }
  }

  // First run (or a corrupted file): seed from whatever Hyprland has right now.
  function initConfig() {
    var seed = []
    if (root.currentLayoutString !== "") seed = root.currentLayoutString.split(",")
    if (seed.length === 0) seed = ["us"]
    root.enabledCodes = seed
    root.configLoaded = true
    configFile.setText(JSON.stringify({ "version": 1, "enabled": seed }))
    Qt.callLater(root.applyConfig)
  }

  function typedKeyboards(list) {
    return list.filter(function (keyboard) {
      return Model.isTypedKeyboard(keyboard.name)
    })
  }

  // --- panel ---------------------------------------------------------------

  function injectPanel() {
    var target = panelLoader.item
    if (!target) return
    target.bar = Qt.binding(function() { return root.bar })
    target.settings = Qt.binding(function() { return root.settings })
    target.anchorItem = button
    target.hostWidget = root
  }

  function open() {
    if (panelLoader.item) panelLoader.item.open()
  }

  function close() {
    if (panelLoader.item) panelLoader.item.close()
  }

  function closeForPopoutSwitch() {
    if (panelLoader.item) panelLoader.item.closeForPopoutSwitch()
  }

  function togglePanel() {
    if (panelLoader.item) panelLoader.item.toggle()
  }

  readonly property real openPanelIndicatorWidth: button.labelWidth
  readonly property real openPanelIndicatorHeight: Math.max(Style.space(10), Math.round(Style.bar.iconSlot * 0.55))

  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  Loader {
    id: panelLoader
    active: true
    source: Qt.resolvedUrl("Panel.qml")
    visible: false
    onLoaded: {
      root.injectPanel()
      Qt.callLater(root.injectPanel)
    }
  }

  Component.onCompleted: {
    briefsProc.running = true
    installedProc.running = true
    root.refresh()
    ensureDirProc.running = true
    auditProc.running = true
  }

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: root.layoutLabel
    fontSize: root.vertical ? Math.min(Style.font.title, Math.max(9, Math.round(root.barSize * 0.42))) : Style.font.title
    horizontalMargin: root.vertical ? 2 : 6
    tooltipText: root.layoutDescription ? root.layoutDescription : "Input language"
    onPressed: function(button) {
      if (button === Qt.LeftButton) root.togglePanel()
      else if (button === Qt.MiddleButton) root.cyclePrev()
      else root.cycleNext()
    }
    onWheelMoved: function(delta) {
      if (delta > 0) root.cycleNext()
      else root.cyclePrev()
    }
  }

  Connections {
    target: Hyprland
    function onRawEvent(event) {
      if (!event || !event.name) return
      var name = String(event.name)
      if (name === "activelayout") {
        var named = Model.eventKeyboardName(event)
        if (named) root.typedKeyboardName = named
      }
      if (name.indexOf("activelayout") !== -1 || name === "configreloaded") root.refresh()
    }
  }

  Process {
    id: ensureDirProc
    command: ["mkdir", "-p",
      Quickshell.env("HOME") + "/.local/state/omarchy/plugins/n0d3x.input-language"]
    onExited: configFile.reload()
  }

  FileView {
    id: configFile
    path: root.configPath
    watchChanges: true
    printErrors: false
    onLoaded: root.loadConfig(text())
    onFileChanged: reload()
    onLoadFailed: root.initConfig()
  }

  // Poll while the seat's shape is in doubt (fresh login, device unplugged,
  // a keyboard that vanished), mirroring omarchy's built-in keyboard widget.
  Timer {
    interval: 10000
    running: !root.keyboardName || root.keyboardUnresolved || root.keyboardCount > 1
    repeat: true
    onTriggered: root.refresh()
  }

  Timer {
    id: refreshTimer
    interval: 600
    onTriggered: root.refresh()
  }

  // The plugin owns the enabled list. If something resets Hyprland (config
  // reload from disk, theme switch, omarchy refresh hyprland), re-apply the
  // saved set once a minute.
  Timer {
    interval: 60000
    running: true
    repeat: true
    onTriggered: auditProc.running = true
  }

  

  Process {
    id: devicesProc
    command: ["hyprctl", "-j", "devices"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        var listed
        try {
          listed = JSON.parse(text || "{}").keyboards
        } catch (error) {
          return
        }
        if (!Array.isArray(listed)) {
          root.keyboardUnresolved = true
          return
        }

        var typed = root.typedKeyboards(listed)
        var keyboard = Model.selectKeyboard(typed, root.typedKeyboardName)
        if (!keyboard || !keyboard.active_keymap) {
          root.keyboardUnresolved = true
          if (typed.length === 0) {
            root.layoutDescription = ""
            root.keyboardName = ""
          }
          return
        }

        root.keyboardUnresolved = false
        root.keyboardCount = typed.length
        root.keyboardName = String(keyboard.name || "")
        root.currentLayoutString = String(keyboard.layout || "")
        root.layoutDescription = String(keyboard.active_keymap || "")
        root.applyConfig()
      }
    }
  }

  Process {
    id: briefsProc
    command: ["xkbcli", "list", "--load-exotic"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.xkbTable = Model.layoutTable(text)
    }
  }

  Process {
    id: installedProc
    command: ["localectl", "list-x11-keymap-layouts"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.downloadedCodes = Model.installedCodes(text)
    }
  }

  Process {
    id: applyProc
    command: []
    onExited: {
      if (root.applyPending) {
        root.applyPending = false
        root.applyConfig()
      }
    }
  }

  Process {
    id: auditProc
    command: ["hyprctl", "-j", "getoption", "input:kb_layout"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        var joined = Model.joined(root.enabledCodes)
        var current = ""
        try {
          current = String(JSON.parse(text || "{}").str || "")
        } catch (error) {
        }
        if (joined !== "" && joined !== current) {
          root.currentLayoutString = current
          root.applyConfig()
        }
      }
    }
  }
}