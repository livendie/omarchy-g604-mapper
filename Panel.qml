pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs.Commons as Commons
import qs.Ui as Ui
import "Model.js" as Model

// Bar widget and panel for remapping a Logitech G604. The mouse state and the
// staged edits live in this plugin's own service (Service.qml), reached only
// through the capability-scoped facade the bar hands third-party widgets.
Ui.Panel {
  id: root
  moduleName: root.pluginId
  // The service owns the single IPC handler (see Service.qml).
  manageIpc: false

  readonly property string pluginId: "io.github.livendie.g604-mapper"

  // The bar injects these when they exist on the widget.
  property string fixedEdge: "center"

  // Untyped handles on the host facades, so this reads the same on 4.5's
  // PluginBarApi and on later bars that add fields such as underFullscreen.
  readonly property var hostBar: root.bar
  readonly property var fonts: Commons.Style.font
  readonly property var spacing: Commons.Style.spacing
  readonly property var popupColors: Commons.Color.popups

  readonly property color foreground: root.hostBar && root.hostBar.foreground !== undefined ? root.hostBar.foreground : Commons.Color.foreground
  readonly property string fontFamily: root.hostBar && root.hostBar.fontFamily ? String(root.hostBar.fontFamily) : Commons.Style.fontFamily
  readonly property color accent: Commons.Color.accent
  readonly property color urgent: Commons.Color.urgent
  readonly property color surface: root.popupColors.background
  readonly property bool vertical: !!root.hostBar && root.hostBar.vertical === true
  readonly property bool underFullscreen: !!root.hostBar && root.hostBar.underFullscreen === true

  // ------------------------------------------------------------ service

  property var svc: null
  readonly property bool ready: root.svc !== null
  readonly property bool connected: root.ready && root.svc.connected
  readonly property var profiles: root.ready ? root.svc.profiles : []
  readonly property var currentProfile: root.ready ? root.svc.currentProfile : null
  readonly property int pendingCount: root.ready ? root.svc.pendingCount : 0
  readonly property bool writing: root.ready && root.svc.writing

  function lookupService() {
    const shell = root.hostBar ? root.hostBar.shell : null
    const next = shell && typeof shell.serviceFor === "function" ? shell.serviceFor(root.pluginId) : null
    if (next && next !== root.svc) {
      root.svc = next
      if (root.opened) root.svc.noteOpen(true)
    }
  }

  // Services load lazily, possibly after this widget. Look until it's there.
  Timer {
    interval: 300
    repeat: true
    running: root.svc === null
    triggeredOnStart: true
    onTriggered: root.lookupService()
  }
  onBarChanged: root.lookupService()

  // IPC arrives at the service; the widget on the focused monitor acts on it.
  readonly property bool onFocusedMonitor: {
    const win = button.QsWindow.window
    const focused = Hyprland.focusedMonitor
    return !!win && !!win.screen && !!focused && win.screen.name === focused.name
  }
  Connections {
    target: root.svc
    function onPanelRequested(action) {
      if (action === "close") root.close()
      else if (!root.onFocusedMonitor) return
      else if (action === "open") root.open()
      else root.toggle()
    }
  }

  // ------------------------------------------------------------ strings

  Commons.Translations {
    id: strings
    directory: Qt.resolvedUrl("i18n")
  }

  function t(key) { return strings.t(key) }
  function fmt(key, arg) { return strings.t(key).arg(arg) }
  function num(value) { return Commons.I18n.formatNumber(value) }
  function controlName(index) { return root.t("control." + Model.control(index).key) }
  function mappingText(mapping) {
    return Model.mappingLabel(mapping, function(k) { return root.t(k) }, function(k, a) { return root.fmt(k, a) })
  }
  function linkText(connection) {
    if (connection === "bluetooth") return root.t("link.bluetooth")
    if (connection === "receiver") return root.t("link.receiver")
    return root.t("link.unknown")
  }

  // ------------------------------------------------------------ editor state

  property int selectedButton: 3
  property string category: "mouse"
  property string zone: "buttons"   // buttons | actions
  property int actionCursor: 0
  property bool cursorActive: false
  property bool recording: false
  property var recordHeld: []

  readonly property var controlOrder: {
    const order = []
    for (let i = 0; i < Model.CONTROLS.length; i++) order.push(Model.CONTROLS[i].index)
    return order
  }
  readonly property var selectedTypes: root.ready ? root.svc.actionTypes(root.selectedButton) : []
  // Passed into the service's lookups so bindings re-read when edits change.
  readonly property var pendingMap: root.ready ? root.svc.pending : ({})
  readonly property var selectedMapping: root.ready ? root.svc.effectiveMapping(root.selectedButton, root.pendingMap) : null
  readonly property var categories: {
    const all = Model.catalog()
    const types = root.selectedTypes
    const out = []
    for (let i = 0; i < all.length; i++) {
      const actions = all[i].actions.filter(function(a) { return Model.supports(a, types) })
      if (actions.length > 0 || (all[i].recorder && (types.length === 0 || types.indexOf(Model.TYPE_MACRO) !== -1 || types.indexOf(Model.TYPE_KEY) !== -1)))
        out.push(Object.assign({}, all[i], { actions: actions }))
    }
    return out
  }
  readonly property var currentCategory: {
    for (let i = 0; i < root.categories.length; i++) if (root.categories[i].id === root.category) return root.categories[i]
    return root.categories.length > 0 ? root.categories[0] : null
  }
  readonly property var currentActions: root.currentCategory ? root.currentCategory.actions : []
  readonly property var pendingIndexes: {
    const staged = root.pendingMap
    const out = []
    if (!root.ready) return out
    for (let i = 0; i < root.controlOrder.length; i++) if (root.svc.isPending(root.controlOrder[i], staged)) out.push(root.controlOrder[i])
    return out
  }

  function selectButton(index) {
    root.stopRecording()
    root.selectedButton = index
    root.category = Model.categoryOf(root.ready ? root.svc.effectiveMapping(index) : null)
    root.actionCursor = 0
  }

  function moveButton(step) {
    const at = root.controlOrder.indexOf(root.selectedButton)
    const next = Math.max(0, Math.min(root.controlOrder.length - 1, at + step))
    root.selectButton(root.controlOrder[next])
  }

  function moveCategory(step) {
    if (root.categories.length === 0) return
    let at = 0
    for (let i = 0; i < root.categories.length; i++) if (root.categories[i].id === root.currentCategory.id) at = i
    const next = Math.max(0, Math.min(root.categories.length - 1, at + step))
    root.category = root.categories[next].id
    root.actionCursor = 0
  }

  function assign(action) {
    if (!root.ready || !action) return
    root.svc.stage(root.selectedButton, action.mapping)
  }

  function startRecording() {
    if (!root.connected) return
    root.recordHeld = []
    root.recording = true
    root.category = "keyboard"
    Qt.callLater(function() {
      const content = panel.loadedContent
      if (content && content.recorder) content.recorder.forceActiveFocus()
    })
  }

  function stopRecording() {
    if (!root.recording) return
    root.recording = false
    root.recordHeld = []
    Qt.callLater(function() { if (panel.loadedContent) panel.loadedContent.forceActiveFocus() })
  }

  function finishRecording(keys) {
    const combo = Model.sortedCombo(keys)
    root.stopRecording()
    if (combo.length > 0 && root.ready) root.svc.stage(root.selectedButton, Model.comboMapping(combo))
  }

  function moveCursor(dx, dy) {
    if (!root.cursorActive) { root.cursorActive = true; return }
    if (root.zone === "buttons") {
      if (dy !== 0) root.moveButton(dy)
      else if (dx > 0 && root.currentActions.length > 0) { root.zone = "actions"; root.actionCursor = 0 }
      return
    }
    if (dy !== 0) { root.moveCategory(dy); return }
    if (dx < 0 && root.actionCursor === 0) { root.zone = "buttons"; return }
    root.actionCursor = Math.max(0, Math.min(root.currentActions.length - 1, root.actionCursor + dx))
  }

  function activateCursor() {
    if (!root.cursorActive) { root.cursorActive = true; return }
    if (root.zone === "buttons") {
      if (root.currentActions.length > 0) { root.zone = "actions"; root.actionCursor = 0 }
      return
    }
    root.assign(root.currentActions[root.actionCursor])
  }

  function textKey(text) {
    if (!root.ready) return
    if (text === "w" || text === "W") root.svc.apply()
    else if (text === "u" || text === "U") root.svc.revert()
    else if (text === "r" || text === "R") root.startRecording()
    else if ((text === "v" || text === "V") && panel.loadedContent) panel.loadedContent.toggleView()
    else if (text >= "1" && text <= "8") root.svc.selectProfile(Number(text) - 1)
  }

  function launchInstaller() {
    Quickshell.execDetached(["omarchy-launch-floating-terminal-with-presentation", "omarchy-pkg-add libratbag"])
    root.close()
  }

  onOpenedChanged: {
    if (root.svc) root.svc.noteOpen(root.opened)
    if (root.opened) {
      root.cursorActive = false
      root.zone = "buttons"
      root.category = Model.categoryOf(root.selectedMapping)
    } else {
      root.stopRecording()
    }
  }
  onUnderFullscreenChanged: if (root.underFullscreen) root.close()
  Component.onDestruction: if (root.svc && root.opened) root.svc.noteOpen(false)

  readonly property string barTooltip: {
    if (!root.ready) return root.t("bar.title")
    if (!root.connected) return root.t("bar.title") + " · " + root.t("state.short." + root.svc.status)
    const p = root.svc.activeProfile
    return root.t("bar.title") + " · " + root.linkText(root.svc.connection)
      + (p ? " · " + root.fmt("profile.label", root.num(p.index + 1)) : "")
      + (root.svc.activeDpi > 0 ? " · " + root.fmt("dpi.value", root.num(root.svc.activeDpi)) : "")
  }

  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  Ui.BarIconButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: root.connected ? "\u{F037D}" : "\u{F037E}"
    dimmed: !root.connected
    tooltipText: root.opened ? "" : root.barTooltip
    onPressed: function(b) {
      if (b === Qt.RightButton && root.ready) root.svc.cycleProfile(1)
      else if (b === Qt.MiddleButton && root.ready) root.svc.refresh(true)
      else root.toggle()
    }
  }

  // Unwritten edits: a small accent mark on the side away from the edge the
  // bar section grows from, so it never shifts neighbouring widgets.
  Rectangle {
    visible: root.pendingCount > 0
    width: Math.max(4, Commons.Style.space(5))
    height: width
    radius: width / 2
    color: root.accent
    x: root.vertical ? Math.round(root.width / 2 + Commons.Style.space(6))
      : (root.fixedEdge === "end" ? Commons.Style.space(3) : root.width - width - Commons.Style.space(3))
    y: Commons.Style.space(root.vertical ? 4 : 5)
  }

  // ------------------------------------------------------------ panel

  Ui.KeyboardPanel {
    id: panel
    anchorItem: button
    owner: root
    bar: root.bar
    open: root.opened
    focusTarget: panel.loadedContent
    contentWidth: panel.fittedContentWidth(Commons.Style.space(640))
    contentHeight: panel.fittedContentHeight(panel.loadedContentHeight)

    content: Ui.PanelKeyCatcher {
      id: catcher
      property alias recorder: recorder
      function toggleView() { schematic.toggleView() }
      anchors.fill: parent
      implicitHeight: column.implicitHeight
      blocked: root.recording
      onMoveRequested: function(dx, dy) { root.moveCursor(dx, dy) }
      onActivateRequested: root.activateCursor()
      onCloseRequested: root.close()
      onDeleteRequested: if (root.zone === "buttons" && root.ready) root.svc.stage(root.selectedButton, { type: Model.TYPE_NONE, value: 0 })
      onTabRequested: function(direction) { root.switchPanel(direction) }
      onTextKey: function(text) { root.textKey(text) }

      // Takes the keyboard while a shortcut is being recorded.
      Item {
        id: recorder
        width: 1
        height: 1
        Keys.onPressed: function(event) {
          event.accepted = true
          if (event.key === Qt.Key_Escape) { root.stopRecording(); return }
          const code = Model.evdevFromScanCode(event.nativeScanCode)
          if (code === 0) return
          if (Model.isModifier(code)) { root.recordHeld = Model.sortedCombo(root.recordHeld.concat([code])); return }
          root.finishRecording(root.recordHeld.concat(Model.heldModifiers(event.modifiers)).concat([code]))
        }
        Keys.onReleased: function(event) {
          event.accepted = true
          if (event.isAutoRepeat) return
          const code = Model.evdevFromScanCode(event.nativeScanCode)
          if (Model.isModifier(code) && root.recordHeld.length > 0) root.finishRecording(root.recordHeld)
        }
      }

      Column {
        id: column
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        spacing: Commons.Style.space(14)

        // ---------- Hero ----------
        Item {
          id: hero
          width: column.width
          implicitHeight: Math.max(heroGlyph.implicitHeight, heroLabels.implicitHeight, linkPill.height)

          Text {
            id: heroGlyph
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            textFormat: Text.PlainText
            text: root.connected ? "\u{F037D}" : "\u{F037E}"
            color: root.connected ? root.accent : Qt.darker(root.foreground, 1.6)
            font.family: root.fontFamily
            font.pixelSize: root.fonts.display
            Behavior on color { ColorAnimation { duration: Commons.Style.duration(200) } }
          }

          Column {
            id: heroLabels
            anchors.left: heroGlyph.right
            anchors.leftMargin: Commons.Style.space(14)
            anchors.right: linkPill.left
            anchors.rightMargin: Commons.Style.space(10)
            anchors.verticalCenter: parent.verticalCenter
            spacing: Commons.Style.space(2)

            Text {
              width: parent.width
              textFormat: Text.PlainText
              text: root.connected && root.svc.device.name !== "" ? root.svc.device.name : root.t("hero.title")
              color: root.foreground
              font.family: root.fontFamily
              font.pixelSize: root.fonts.title
              font.bold: true
              elide: Text.ElideRight
            }

            Text {
              width: parent.width
              textFormat: Text.PlainText
              text: {
                if (!root.ready) return root.t("state.short.unknown").toUpperCase()
                if (root.writing) return root.t("hero.writing").toUpperCase()
                if (!root.connected) return root.t("state.short." + root.svc.status).toUpperCase()
                const p = root.svc.activeProfile
                const parts = [root.fmt("profile.label", root.num(p ? p.index + 1 : 1))]
                if (root.svc.activeDpi > 0) parts.push(root.fmt("dpi.value", root.num(root.svc.activeDpi)))
                if (p && p.reportRate > 0) parts.push(root.fmt("rate.value", root.num(p.reportRate)))
                return parts.join("  ·  ").toUpperCase()
              }
              color: Qt.darker(root.foreground, 1.4)
              font.family: root.fontFamily
              font.pixelSize: root.fonts.caption
              font.bold: true
              font.letterSpacing: 1.2
              elide: Text.ElideRight
            }
          }

          Rectangle {
            id: linkPill
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            visible: root.connected
            height: linkRow.implicitHeight + Commons.Style.space(8)
            width: linkRow.implicitWidth + Commons.Style.space(16)
            radius: Commons.Style.cornerRadius > 0 ? height / 2 : 0
            color: Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.1)
            border.width: 1
            border.color: Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.55)

            Row {
              id: linkRow
              anchors.centerIn: parent
              spacing: Commons.Style.space(6)
              Text {
                anchors.verticalCenter: parent.verticalCenter
                textFormat: Text.PlainText
                text: root.ready && root.svc.connection === "bluetooth" ? "\u{F00AF}" : "\u{F0003}"
                color: root.accent
                font.family: root.fontFamily
                font.pixelSize: root.fonts.bodySmall
              }
              Text {
                anchors.verticalCenter: parent.verticalCenter
                textFormat: Text.PlainText
                text: root.ready ? root.linkText(root.svc.connection).toUpperCase() : ""
                color: root.accent
                font.family: root.fontFamily
                font.pixelSize: root.fonts.caption
                font.bold: true
                font.letterSpacing: 1.2
              }
            }
          }
        }

        // Activity line: sweeps while the mouse is being read or written.
        Item {
          width: column.width
          height: Math.max(1, Commons.Style.space(2))
          clip: true
          Rectangle {
            anchors.fill: parent
            color: Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, 0.1)
          }
          Rectangle {
            id: sweep
            width: parent.width * 0.28
            height: parent.height
            visible: root.ready && root.svc.busy
            gradient: Gradient {
              orientation: Gradient.Horizontal
              GradientStop { position: 0; color: "transparent" }
              GradientStop { position: 0.5; color: root.accent }
              GradientStop { position: 1; color: "transparent" }
            }
            NumberAnimation on x {
              running: sweep.visible && !Commons.Style.reduceMotion
              loops: Animation.Infinite
              from: -sweep.width
              to: column.width
              duration: 1100
            }
          }
        }

        // ---------- Not connected ----------
        Column {
          id: stateCard
          visible: !root.connected
          width: column.width
          spacing: Commons.Style.space(10)
          readonly property string status: root.ready ? root.svc.status : "unknown"

          Text {
            width: parent.width
            textFormat: Text.PlainText
            text: root.t("state.title." + stateCard.status)
            color: root.foreground
            font.family: root.fontFamily
            font.pixelSize: root.fonts.subtitle
            font.bold: true
            wrapMode: Text.Wrap
          }
          Text {
            width: parent.width
            textFormat: Text.PlainText
            text: root.t("state.body." + stateCard.status)
            color: Qt.darker(root.foreground, 1.3)
            font.family: root.fontFamily
            font.pixelSize: root.fonts.bodySmall
            wrapMode: Text.Wrap
            lineHeight: 1.25
          }
          Row {
            spacing: Commons.Style.space(8)
            Ui.Button {
              visible: stateCard.status === "no-daemon"
              iconText: "\u{F01DA}"
              text: root.t("state.install")
              foreground: root.foreground
              fontFamily: root.fontFamily
              fontSize: root.fonts.bodySmall
              bordered: true
              active: true
              onClicked: root.launchInstaller()
            }
            Ui.Button {
              iconText: "\u{F0450}"
              text: root.t("state.retry")
              foreground: root.foreground
              fontFamily: root.fontFamily
              fontSize: root.fonts.bodySmall
              bordered: true
              onClicked: if (root.ready) root.svc.refresh(true)
            }
          }
        }

        // ---------- Connected ----------
        Column {
          id: workspace
          visible: root.connected
          width: column.width
          spacing: Commons.Style.space(14)

          // Profiles and DPI stages.
          Row {
            width: workspace.width
            spacing: Commons.Style.space(18)

            Column {
              id: profileBlock
              spacing: Commons.Style.space(8)
              Ui.PanelSectionHeader {
                text: root.t("section.profiles")
                foreground: root.foreground
                fontFamily: root.fontFamily
              }
              Row {
                spacing: Commons.Style.space(6)
                Repeater {
                  model: root.profiles
                  delegate: Ui.Button {
                    id: profileButton
                    required property var modelData
                    required property int index
                    text: root.fmt("profile.short", root.num(profileButton.modelData.index + 1))
                    readonly property bool inUse: profileButton.index === root.svc.inUsePosition
                    iconText: profileButton.inUse ? "\u{F09DF}" : ""
                    iconSize: root.fonts.caption
                    tooltipText: profileButton.inUse ? root.t("profile.activeHint")
                      : (profileButton.modelData.disabled ? root.t("profile.offHint") : root.t("profile.editHint"))
                    foreground: root.foreground
                    fontFamily: root.fontFamily
                    fontSize: root.fonts.bodySmall
                    bordered: true
                    active: root.svc.editProfile === profileButton.index
                    opacity: profileButton.modelData.disabled ? 0.45 : 1
                    onClicked: root.svc.selectProfile(profileButton.index)
                    onRightClicked: root.svc.activateProfile(profileButton.index)
                  }
                }
                Ui.Button {
                  visible: root.currentProfile !== null && !root.currentProfile.disabled && root.svc.editProfile !== root.svc.inUsePosition
                  text: root.t("profile.makeActive")
                  foreground: root.foreground
                  fontFamily: root.fontFamily
                  fontSize: root.fonts.bodySmall
                  onClicked: root.svc.activateProfile(root.svc.editProfile)
                }
              }
            }

            Column {
              spacing: Commons.Style.space(8)
              visible: root.currentProfile !== null && root.currentProfile.resolutions.length > 0
              Ui.PanelSectionHeader {
                text: root.t("section.dpi")
                foreground: root.foreground
                fontFamily: root.fontFamily
              }
              Row {
                spacing: Commons.Style.space(4)
                Repeater {
                  model: root.currentProfile ? root.currentProfile.resolutions : []
                  delegate: Ui.Button {
                    id: dpiButton
                    required property var modelData
                    text: root.num(dpiButton.modelData.dpi)
                    tooltipText: root.t("dpi.hint")
                    foreground: root.foreground
                    fontFamily: root.fontFamily
                    fontSize: root.fonts.bodySmall
                    horizontalPadding: Commons.Style.space(7)
                    bordered: dpiButton.modelData.active
                    active: dpiButton.modelData.active
                    onClicked: root.svc.activateResolution(dpiButton.modelData)
                  }
                }
              }
            }
          }

          // Editing a profile the mouse isn't running: say so before anyone
          // wonders why a button didn't change.
          Rectangle {
            id: profileBanner
            readonly property bool offProfile: root.currentProfile !== null && root.svc.editProfile !== root.svc.inUsePosition
            visible: profileBanner.offProfile
            width: workspace.width
            height: bannerRow.implicitHeight + Commons.Style.space(12)
            radius: Commons.Style.cornerRadius > 0 ? Commons.Style.space(4) : 0
            color: Qt.rgba(root.urgent.r, root.urgent.g, root.urgent.b, 0.1)
            border.width: 1
            border.color: Qt.rgba(root.urgent.r, root.urgent.g, root.urgent.b, 0.6)

            Row {
              id: bannerRow
              anchors.left: parent.left
              anchors.leftMargin: Commons.Style.space(12)
              anchors.right: bannerAction.left
              anchors.rightMargin: Commons.Style.space(10)
              anchors.verticalCenter: parent.verticalCenter
              spacing: Commons.Style.space(10)
              Text {
                anchors.verticalCenter: parent.verticalCenter
                textFormat: Text.PlainText
                text: "\u{F0026}"
                color: root.urgent
                font.family: root.fontFamily
                font.pixelSize: root.fonts.body
              }
              Text {
                anchors.verticalCenter: parent.verticalCenter
                width: bannerRow.width - Commons.Style.space(30)
                textFormat: Text.PlainText
                text: {
                  if (!profileBanner.offProfile) return ""
                  const editing = root.num(root.currentProfile.index + 1)
                  const using = root.svc.activeProfile ? root.num(root.svc.activeProfile.index + 1) : "?"
                  return root.currentProfile.disabled
                    ? root.t("banner.disabled").arg(editing).arg(using)
                    : root.t("banner.inactive").arg(editing).arg(using)
                }
                color: root.foreground
                font.family: root.fontFamily
                font.pixelSize: root.fonts.caption
                wrapMode: Text.Wrap
              }
            }

            Ui.Button {
              id: bannerAction
              anchors.right: parent.right
              anchors.rightMargin: Commons.Style.space(8)
              anchors.verticalCenter: parent.verticalCenter
              visible: root.svc.inUsePosition >= 0
              text: root.svc.activeProfile ? root.fmt("banner.editInUse", root.num(root.svc.activeProfile.index + 1)) : ""
              foreground: root.foreground
              fontFamily: root.fontFamily
              fontSize: root.fonts.caption
              bordered: true
              onClicked: root.svc.selectProfile(root.svc.inUsePosition)
            }
          }

          // Schematic beside the list of controls.
          Row {
            id: mainRow
            width: workspace.width
            spacing: Commons.Style.space(14)
            readonly property real rowHeight: Math.max(Commons.Style.space(22), root.fonts.bodySmall + Commons.Style.space(10))

            MouseSchematic {
              id: schematic
              width: Math.round(mainRow.width * 0.42)
              height: controlList.height
              foreground: root.foreground
              accent: root.accent
              background: root.surface
              fontFamily: root.fontFamily
              selectedIndex: root.selectedButton
              pendingIndexes: root.pendingIndexes
              interactive: !root.writing
              topLabel: root.t("view.top").toUpperCase()
              sideLabel: root.t("view.side").toUpperCase()
              thumbLabel: root.t("view.thumb").toUpperCase()
              dragHint: root.t("view.dragHint").toUpperCase()
              onPicked: function(index) { root.cursorActive = false; root.selectButton(index) }
            }

            Column {
              id: controlList
              width: mainRow.width - Math.round(mainRow.width * 0.42) - mainRow.spacing
              spacing: Commons.Style.space(1)

              Repeater {
                model: Model.CONTROLS
                delegate: Rectangle {
                  id: controlRow
                  required property var modelData
                  readonly property int buttonIndex: controlRow.modelData.index
                  readonly property bool selected: root.selectedButton === controlRow.buttonIndex
                  readonly property bool cursor: controlRow.selected && root.cursorActive && root.zone === "buttons"
                  readonly property bool staged: root.pendingIndexes.indexOf(controlRow.buttonIndex) !== -1
                  readonly property var mapping: root.ready ? root.svc.effectiveMapping(controlRow.buttonIndex, root.pendingMap) : null
                  width: controlList.width
                  height: mainRow.rowHeight
                  radius: Commons.Style.cornerRadius > 0 ? Commons.Style.space(3) : 0
                  color: controlRow.selected ? Qt.rgba(root.accent.r, root.accent.g, root.accent.b, controlRow.cursor ? 0.2 : 0.13)
                    : (rowMouse.containsMouse ? Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, 0.06) : "transparent")
                  Behavior on color { ColorAnimation { duration: Commons.Style.duration(120) } }

                  Rectangle {
                    visible: controlRow.selected
                    width: Math.max(2, Commons.Style.space(2))
                    height: parent.height - Commons.Style.space(6)
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    color: root.accent
                  }

                  Rectangle {
                    id: codeChip
                    anchors.left: parent.left
                    anchors.leftMargin: Commons.Style.space(8)
                    anchors.verticalCenter: parent.verticalCenter
                    width: Commons.Style.space(28)
                    height: parent.height - Commons.Style.space(8)
                    color: "transparent"
                    border.width: 1
                    border.color: controlRow.selected ? root.accent : Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, 0.3)
                    radius: Commons.Style.cornerRadius > 0 ? 2 : 0
                    Text {
                      anchors.centerIn: parent
                      textFormat: Text.PlainText
                      text: controlRow.modelData.code
                      color: controlRow.selected ? root.accent : root.foreground
                      font.family: root.fontFamily
                      font.pixelSize: root.fonts.caption
                      font.bold: true
                    }
                  }

                  Text {
                    id: controlName
                    anchors.left: codeChip.right
                    anchors.leftMargin: Commons.Style.space(8)
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.min(implicitWidth, parent.width * 0.42)
                    textFormat: Text.PlainText
                    text: root.controlName(controlRow.buttonIndex)
                    color: root.foreground
                    font.family: root.fontFamily
                    font.pixelSize: root.fonts.bodySmall
                    elide: Text.ElideRight
                  }

                  Text {
                    anchors.left: controlName.right
                    anchors.leftMargin: Commons.Style.space(8)
                    anchors.right: stagedDot.left
                    anchors.rightMargin: Commons.Style.space(6)
                    anchors.verticalCenter: parent.verticalCenter
                    horizontalAlignment: Text.AlignRight
                    textFormat: Text.PlainText
                    text: root.mappingText(controlRow.mapping)
                    color: controlRow.staged ? root.accent : Qt.darker(root.foreground, 1.3)
                    font.family: root.fontFamily
                    font.pixelSize: root.fonts.bodySmall
                    font.bold: controlRow.staged
                    elide: Text.ElideLeft
                  }

                  Rectangle {
                    id: stagedDot
                    anchors.right: parent.right
                    anchors.rightMargin: Commons.Style.space(8)
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.max(4, Commons.Style.space(5))
                    height: width
                    radius: width / 2
                    color: controlRow.staged ? root.accent : "transparent"
                  }

                  MouseArea {
                    id: rowMouse
                    anchors.fill: parent
                    enabled: !root.writing
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: { root.cursorActive = false; root.selectButton(controlRow.buttonIndex) }
                  }
                }
              }
            }
          }

          Ui.PanelSeparator { foreground: root.foreground }

          // ---------- Assign ----------
          Column {
            id: editor
            width: workspace.width
            spacing: Commons.Style.space(10)

            Item {
              width: editor.width
              implicitHeight: Math.max(assignHeader.implicitHeight, assignNow.implicitHeight)
              Ui.PanelSectionHeader {
                id: assignHeader
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                text: root.fmt("section.assign", Model.control(root.selectedButton).code + "  " + root.controlName(root.selectedButton))
                foreground: root.foreground
                fontFamily: root.fontFamily
              }
              Text {
                id: assignNow
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                width: Math.min(implicitWidth, editor.width * 0.5)
                horizontalAlignment: Text.AlignRight
                textFormat: Text.PlainText
                text: root.fmt("assign.current", root.mappingText(root.selectedMapping))
                color: Qt.darker(root.foreground, 1.3)
                font.family: root.fontFamily
                font.pixelSize: root.fonts.caption
                elide: Text.ElideLeft
              }
            }

            // Categories.
            Flow {
              width: editor.width
              spacing: Commons.Style.space(4)
              Repeater {
                model: root.categories
                delegate: Ui.Button {
                  id: categoryButton
                  required property var modelData
                  readonly property bool current: root.currentCategory !== null && root.currentCategory.id === categoryButton.modelData.id
                  iconText: categoryButton.modelData.glyph
                  iconSize: root.fonts.bodySmall
                  text: root.t(categoryButton.modelData.labelKey)
                  foreground: root.foreground
                  fontFamily: root.fontFamily
                  fontSize: root.fonts.bodySmall
                  horizontalPadding: Commons.Style.space(9)
                  bordered: categoryButton.current
                  active: categoryButton.current
                  hasCursor: categoryButton.current && root.cursorActive && root.zone === "actions"
                  onClicked: { root.stopRecording(); root.category = categoryButton.modelData.id; root.actionCursor = 0 }
                }
              }
            }

            // Shortcut recorder.
            Rectangle {
              id: recordBox
              visible: root.currentCategory !== null && root.currentCategory.recorder === true
              width: editor.width
              height: recordRow.implicitHeight + Commons.Style.space(14)
              radius: Commons.Style.cornerRadius > 0 ? Commons.Style.space(4) : 0
              color: root.recording ? Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.1) : Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, 0.03)
              border.width: root.recording ? 2 : 1
              border.color: root.recording ? root.accent : Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, recordMouse.containsMouse ? 0.5 : 0.25)

              Row {
                id: recordRow
                anchors.left: parent.left
                anchors.leftMargin: Commons.Style.space(12)
                anchors.verticalCenter: parent.verticalCenter
                spacing: Commons.Style.space(10)

                Rectangle {
                  anchors.verticalCenter: parent.verticalCenter
                  width: Commons.Style.space(8)
                  height: width
                  radius: width / 2
                  color: root.recording ? root.urgent : Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, 0.4)
                  SequentialAnimation on opacity {
                    running: root.recording && !Commons.Style.reduceMotion
                    loops: Animation.Infinite
                    alwaysRunToEnd: true
                    NumberAnimation { from: 1; to: 0.3; duration: 600; easing.type: Easing.InOutSine }
                    NumberAnimation { from: 0.3; to: 1; duration: 600; easing.type: Easing.InOutSine }
                  }
                }

                Text {
                  anchors.verticalCenter: parent.verticalCenter
                  textFormat: Text.PlainText
                  text: root.recording
                    ? (root.recordHeld.length > 0 ? Model.comboLabel(root.recordHeld) + " + …" : root.t("recorder.listening"))
                    : root.t("recorder.prompt")
                  color: root.recording ? root.accent : root.foreground
                  font.family: root.fontFamily
                  font.pixelSize: root.fonts.bodySmall
                  font.bold: root.recording
                }
              }

              Text {
                anchors.right: parent.right
                anchors.rightMargin: Commons.Style.space(12)
                anchors.verticalCenter: parent.verticalCenter
                textFormat: Text.PlainText
                text: root.recording ? root.t("recorder.cancelHint") : root.t("recorder.hint")
                color: Qt.darker(root.foreground, 1.5)
                font.family: root.fontFamily
                font.pixelSize: root.fonts.caption
              }

              MouseArea {
                id: recordMouse
                anchors.fill: parent
                enabled: !root.writing
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.recording ? root.stopRecording() : root.startRecording()
              }
            }

            // Actions.
            Flow {
              id: actionFlow
              width: editor.width
              spacing: Commons.Style.space(6)
              Repeater {
                model: root.currentActions
                delegate: Ui.Button {
                  id: actionButton
                  required property var modelData
                  required property int index
                  readonly property bool current: Model.sameMapping(Model.fitMapping(actionButton.modelData.mapping, root.selectedTypes), root.selectedMapping)
                  iconText: actionButton.modelData.glyph
                  iconSize: root.fonts.bodySmall
                  text: root.t(actionButton.modelData.labelKey)
                  tooltipText: Array.isArray(actionButton.modelData.keys) ? Model.comboLabel(actionButton.modelData.keys) : ""
                  foreground: root.foreground
                  fontFamily: root.fontFamily
                  fontSize: root.fonts.bodySmall
                  horizontalPadding: Commons.Style.space(10)
                  verticalPadding: Commons.Style.space(6)
                  bordered: true
                  active: actionButton.current
                  hasCursor: root.cursorActive && root.zone === "actions" && root.actionCursor === actionButton.index
                  enabled: !root.writing
                  onClicked: root.assign(actionButton.modelData)
                  onHovered: function(h) { if (h && root.zone === "actions") root.actionCursor = actionButton.index }
                }
              }
            }

            Text {
              visible: root.currentCategory !== null && root.currentCategory.recorder === true
              width: editor.width
              textFormat: Text.PlainText
              text: root.t("recorder.note")
              color: Qt.darker(root.foreground, 1.6)
              font.family: root.fontFamily
              font.pixelSize: root.fonts.caption
              wrapMode: Text.Wrap
            }
          }

          Ui.PanelSeparator { foreground: root.foreground }

          // ---------- Footer ----------
          Item {
            width: workspace.width
            implicitHeight: Math.max(footerText.implicitHeight, writeButton.implicitHeight)

            Text {
              id: footerText
              anchors.left: parent.left
              anchors.right: footerButtons.left
              anchors.rightMargin: Commons.Style.space(10)
              anchors.verticalCenter: parent.verticalCenter
              textFormat: Text.PlainText
              text: {
                if (!root.ready) return ""
                if (root.svc.writing) return root.t("hero.writing")
                if (root.svc.noticeKey === "notice.written")
                  return strings.tn("notice.written", Number(root.svc.noticeArg)).arg(root.num(Number(root.svc.noticeArg)))
                if (root.svc.noticeKey !== "") {
                  const arg = (root.svc.noticeKey === "notice.reconnected" || root.svc.noticeKey === "notice.pendingDropped") ? root.linkText(root.svc.noticeArg)
                    : (/^[0-9]+$/.test(root.svc.noticeArg) ? root.num(Number(root.svc.noticeArg)) : root.svc.noticeArg)
                  return root.fmt(root.svc.noticeKey, arg)
                }
                if (root.pendingCount > 0) return strings.tn("footer.pending", root.pendingCount).arg(root.num(root.pendingCount))
                return root.t("footer.hint")
              }
              color: root.ready && root.svc.noticeError ? root.urgent
                : (root.pendingCount > 0 ? root.accent : Qt.darker(root.foreground, 1.5))
              font.family: root.fontFamily
              font.pixelSize: root.fonts.caption
              elide: Text.ElideRight
            }

            Row {
              id: footerButtons
              anchors.right: parent.right
              anchors.verticalCenter: parent.verticalCenter
              spacing: Commons.Style.space(6)

              Ui.Button {
                iconText: "\u{F054D}"
                text: root.t("footer.revert")
                foreground: root.foreground
                fontFamily: root.fontFamily
                fontSize: root.fonts.bodySmall
                enabled: root.pendingCount > 0 && !root.writing
                opacity: enabled ? 1 : 0.4
                onClicked: root.svc.revert()
              }
              Ui.Button {
                id: writeButton
                iconText: "\u{F0193}"
                text: root.t("footer.write")
                foreground: root.foreground
                fontFamily: root.fontFamily
                fontSize: root.fonts.bodySmall
                bordered: true
                active: root.pendingCount > 0
                enabled: root.pendingCount > 0 && !root.writing
                opacity: enabled ? 1 : 0.4
                onClicked: root.svc.apply()
              }
            }
          }
        }
      }
    }
  }
}
