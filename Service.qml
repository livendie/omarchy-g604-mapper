pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Io
import qs.Commons as Commons
import "Model.js" as Model

// One instance per shell, shared by the bar widget on every monitor. It owns
// the mouse state read from ratbagd, the edits staged but not yet written, and
// the g604ctl processes that read and write the mouse. Nothing here touches
// another plugin or the host shell; the widget reaches it only through its own
// plugin's serviceFor().
Item {
  id: root

  // Injected by the shell when the service loads.
  property var manifest: null

  readonly property string helperPath: {
    const dir = root.manifest && root.manifest.__sourceDir ? String(root.manifest.__sourceDir) : ""
    const base = dir !== "" ? "file://" + dir.replace(/\/+$/, "") + "/g604ctl" : String(Qt.resolvedUrl("g604ctl"))
    return decodeURIComponent(base.replace(/^file:\/\//, ""))
  }

  // unknown | ok | no-device | no-daemon | no-busctl | denied | timeout | error
  property string status: "unknown"
  property var device: null
  readonly property var profiles: root.device ? root.device.profiles : []
  readonly property bool connected: root.status === "ok" && root.device !== null
  readonly property string connection: root.device ? root.device.connection : "unknown"

  // Which onboard profile the panel is editing, by position in `profiles`.
  property int editProfile: 0
  readonly property var currentProfile: root.profiles.length > 0
    ? root.profiles[Math.max(0, Math.min(root.editProfile, root.profiles.length - 1))] : null
  // The profile the mouse is really running, by position in `profiles`.
  // ratbagd's IsActive can't always be taken at its word: libratbag 0.18
  // reports some G604 firmware one slot high (its INDEX_OFFSET quirk), so it
  // can name a disabled slot, which the mouse never runs. Then the enabled
  // slot just below it, or the first enabled one, is the one in use.
  readonly property int inUsePosition: root.inUseOf(root.profiles)
  readonly property var activeProfile: root.inUsePosition >= 0 ? root.profiles[root.inUsePosition] : null

  function inUseOf(list) {
    let reported = -1
    for (let i = 0; i < list.length; i++) if (list[i].active) reported = i
    if (reported >= 0 && !list[reported].disabled) return reported
    if (reported > 0 && !list[reported - 1].disabled) return reported - 1
    for (let i = 0; i < list.length; i++) if (!list[i].disabled) return i
    return reported
  }
  readonly property int activeDpi: {
    const p = root.activeProfile
    if (!p) return 0
    for (let i = 0; i < p.resolutions.length; i++) if (p.resolutions[i].active) return p.resolutions[i].dpi
    return 0
  }

  // Staged edits: "<profile index>:<button index>" -> mapping. Reassigned
  // whole so bindings notice. They belong to one device (pendingDevice): they
  // are dropped if the mouse ratbagd reports changes, and never written to
  // another one.
  property var pending: ({})
  property string pendingDevice: ""
  readonly property int pendingCount: Object.keys(root.pending).length

  property bool loading: false
  property bool writing: false
  readonly property bool busy: root.loading || root.writing
  property bool loadedOnce: false

  // Last outcome for the footer: a translation key plus an optional argument.
  property string noticeKey: ""
  property string noticeArg: ""
  property bool noticeError: false

  // Panels that are open right now, so polling can speed up for them.
  property int openPanels: 0
  readonly property bool watched: root.openPanels > 0

  property bool snapshotQueued: false
  property string lastDevicePath: ""

  function noteOpen(isOpen) {
    root.openPanels = Math.max(0, root.openPanels + (isOpen ? 1 : -1))
    if (isOpen) root.refresh(true)
  }

  function notice(key, arg, isError) {
    root.noticeKey = key
    root.noticeArg = arg === undefined || arg === null ? "" : String(arg).slice(0, 200)
    root.noticeError = isError === true
    noticeClear.restart()
  }

  function pendingKey(profileIndex, buttonIndex) {
    return String(profileIndex) + ":" + String(buttonIndex)
  }

  function buttonFor(profile, buttonIndex) {
    if (!profile) return null
    for (let i = 0; i < profile.buttons.length; i++) if (profile.buttons[i].index === buttonIndex) return profile.buttons[i]
    return null
  }

  // What a button will do once pending edits are written.
  // `stagedMap` lets a caller's binding depend on the edits it reads.
  function effectiveMapping(buttonIndex, stagedMap) {
    const p = root.currentProfile
    if (!p) return null
    const staged = (stagedMap || root.pending)[root.pendingKey(p.index, buttonIndex)]
    if (staged) return staged
    const b = root.buttonFor(p, buttonIndex)
    return b ? b.mapping : null
  }

  function isPending(buttonIndex, stagedMap) {
    const p = root.currentProfile
    return !!p && (stagedMap || root.pending)[root.pendingKey(p.index, buttonIndex)] !== undefined
  }

  function actionTypes(buttonIndex) {
    const b = root.buttonFor(root.currentProfile, buttonIndex)
    return b ? b.actionTypes : []
  }

  function stage(buttonIndex, mapping) {
    const p = root.currentProfile
    const b = root.buttonFor(p, buttonIndex)
    if (!p || !b || !mapping || root.writing) return
    const fitted = Model.fitMapping(mapping, b.actionTypes)
    const key = root.pendingKey(p.index, buttonIndex)
    if (root.pendingCount > 0 && root.pendingDevice !== root.device.path) root.pending = ({})
    const next = Object.assign({}, root.pending)
    if (Model.sameMapping(fitted, b.mapping)) delete next[key]
    else next[key] = fitted
    root.pending = next
    root.pendingDevice = Object.keys(next).length > 0 ? root.device.path : ""
    root.noticeKey = ""
  }

  function revert() {
    if (root.writing) return
    root.clearPending()
    root.notice("notice.reverted", "", false)
  }

  function clearPending() {
    root.pending = ({})
    root.pendingDevice = ""
  }

  function selectProfile(position) {
    if (position < 0 || position >= root.profiles.length) return
    root.editProfile = position
  }

  function refresh(full) {
    if (!root.helperPath) return
    if (root.writing) { root.snapshotQueued = true; return }
    if (full === true || root.watched || !root.loadedOnce) {
      if (snapshotProc.running) { root.snapshotQueued = true; return }
      root.loading = true
      snapshotProc.running = true
    } else if (!probeProc.running && !snapshotProc.running) {
      probeProc.running = true
    }
  }

  function run(args) {
    if (root.writing || !root.device || !root.helperPath) return false
    root.writing = true
    actionProc.command = ["python3", "-I", root.helperPath].concat(args)
    actionProc.running = true
    return true
  }

  function apply() {
    if (root.pendingCount === 0 || !root.device) return
    // Edits staged for another device are never written here.
    if (root.pendingDevice !== root.device.path) {
      root.clearPending()
      root.notice("notice.pendingDropped", root.device.connection, true)
      return
    }
    const changes = []
    const keys = Object.keys(root.pending)
    for (let i = 0; i < keys.length; i++) {
      const parts = keys[i].split(":")
      const profileIndex = Number(parts[0])
      const buttonIndex = Number(parts[1])
      let profile = null
      for (let j = 0; j < root.profiles.length; j++) if (root.profiles[j].index === profileIndex) profile = root.profiles[j]
      const button = root.buttonFor(profile, buttonIndex)
      if (!button) continue
      const mapping = root.pending[keys[i]]
      changes.push({ path: button.path, type: mapping.type, value: mapping.value })
    }
    if (changes.length === 0) { root.clearPending(); return }
    actionProc.kind = "apply"
    actionProc.count = changes.length
    // g604ctl checks again that every button belongs to this device before
    // it writes anything.
    root.run(["apply", root.pendingDevice, JSON.stringify(changes)])
  }

  function activateProfile(position) {
    const p = root.profiles[position]
    if (!p || p.disabled || position === root.inUsePosition || !root.device) return
    actionProc.kind = "profile"
    actionProc.count = p.index + 1
    root.run(["activate-profile", root.device.path, p.path])
  }

  // Step the mouse's active onboard profile, skipping disabled ones.
  function cycleProfile(step) {
    const n = root.profiles.length
    if (n < 2) return
    const start = Math.max(0, root.inUsePosition)
    for (let k = 1; k <= n; k++) {
      const at = ((start + step * k) % n + n) % n
      if (!root.profiles[at].disabled) { root.activateProfile(at); return }
    }
  }

  function activateResolution(resolution) {
    if (!resolution || resolution.active || !root.device) return
    actionProc.kind = "dpi"
    actionProc.count = resolution.dpi
    root.run(["activate-resolution", root.device.path, resolution.path])
  }

  function parse(text) {
    try {
      const reply = JSON.parse(String(text || "").slice(0, 2000000))
      return reply && typeof reply === "object" ? reply : null
    } catch (e) {
      return null
    }
  }

  function takeSnapshot(reply) {
    if (!reply) { root.status = "error"; return }
    if (!reply.ok) {
      root.status = String(reply.status || "error")
      if (root.status !== "gone") root.device = null
      return
    }
    root.status = String(reply.status || "error")
    if (root.status !== "ok") { root.device = null; return }
    const next = Model.sanitizeDevice(reply.device)
    if (!next) { root.status = "error"; return }
    if (root.lastDevicePath !== "" && next.path !== root.lastDevicePath) {
      // A different device (or the same mouse rejoining under a new one):
      // staged edits can't be trusted to match it, so drop them and say so.
      if (root.pendingCount > 0) {
        root.clearPending()
        root.notice("notice.pendingDropped", next.connection, true)
      } else {
        root.notice("notice.reconnected", next.connection, false)
      }
    }
    root.lastDevicePath = next.path
    if (!root.loadedOnce || root.device === null) {
      // Open on the profile the mouse is running.
      root.editProfile = Math.max(0, root.inUseOf(next.profiles))
    }
    root.editProfile = Math.max(0, Math.min(root.editProfile, next.profiles.length - 1))
    root.device = next
  }

  Process {
    id: snapshotProc
    command: ["python3", "-I", root.helperPath, "snapshot"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.takeSnapshot(root.parse(text))
    }
    onExited: function(exitCode) {
      root.loading = false
      root.loadedOnce = true
      if (exitCode !== 0 && root.status === "unknown") root.status = "error"
      if (root.snapshotQueued) {
        root.snapshotQueued = false
        Qt.callLater(function() { root.refresh(true) })
      }
    }
  }

  // Cheap check while no panel is open: is the mouse there, and on which link?
  Process {
    id: probeProc
    command: ["python3", "-I", root.helperPath, "probe"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        const reply = root.parse(text)
        if (!reply) return
        const status = reply.ok ? String(reply.status || "error") : String(reply.status || "error")
        const path = reply.device ? String(reply.device.path || "") : ""
        // A new link or a returning mouse needs the full picture.
        if (status !== root.status || (status === "ok" && path !== root.lastDevicePath)) {
          Qt.callLater(function() { root.refresh(true) })
        }
      }
    }
  }

  Process {
    id: actionProc
    property string kind: ""
    property int count: 0
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        const reply = root.parse(text)
        if (reply && reply.ok) {
          if (actionProc.kind === "apply") {
            root.clearPending()
            root.notice("notice.written", actionProc.count, false)
          } else if (actionProc.kind === "profile") {
            root.notice("notice.profileActive", actionProc.count, false)
          } else {
            root.notice("notice.dpiActive", actionProc.count, false)
          }
        } else {
          root.notice("notice.writeFailed", reply ? reply.error : "", true)
        }
      }
    }
    onExited: {
      root.writing = false
      Qt.callLater(function() { root.refresh(true) })
    }
  }

  // One IPC handler for the whole shell. The bar widget on the focused
  // monitor answers open/toggle; close reaches every monitor's panel.
  signal panelRequested(string action)

  Commons.ShellIpc {
    target: "io.github.livendie.g604-mapper"

    function open(): void { root.panelRequested("open") }
    function show(): void { root.panelRequested("open") }
    function toggle(): void { root.panelRequested("toggle") }
    function close(): void { root.panelRequested("close") }
    function hide(): void { root.panelRequested("close") }
    function nextProfile(): void { root.cycleProfile(1) }
    function previousProfile(): void { root.cycleProfile(-1) }
    function refresh(): void { root.refresh(true) }
    function status(): string {
      if (!root.connected) return root.status
      return "ok " + root.connection + " profile=" + (root.activeProfile ? root.activeProfile.index + 1 : 0) + " dpi=" + root.activeDpi
    }
  }

  Timer {
    id: noticeClear
    interval: 6000
    onTriggered: if (!root.noticeError) root.noticeKey = ""
  }

  // Fast while a panel is open (DPI and profile buttons on the mouse change
  // state), slow and cheap otherwise so the bar icon knows the link.
  Timer {
    interval: root.watched ? 6000 : 20000
    running: true
    repeat: true
    onTriggered: root.refresh(false)
  }

  Component.onCompleted: Qt.callLater(function() { root.refresh(true) })
}
