pragma ComponentBehavior: Bound
import QtQuick
import qs.Commons as Commons
import "Model.js" as Model
import "Geometry.js" as Geo

// A 3D wireframe of the G604 that turns about its long axis. Seen from above
// its contour slices read as a topographic map of the shell; turned to the
// left side, they stack into the profile and the thumb keys come round to
// face you. Drag to turn it (and tilt it, vertically); it follows the pointer
// one to one and springs to the nearer view when let go, carrying the flick.
// Controls are crisp 2D hotspots pinned to their projected 3D positions, and
// fade as they turn away.
Item {
  id: root

  property color foreground: Commons.Color.foreground
  property color accent: Commons.Color.accent
  property color background: Commons.Color.background
  property string fontFamily: Commons.Style.fontFamily
  property int selectedIndex: 0
  // Button indices with staged, unwritten edits.
  property var pendingIndexes: []
  property bool interactive: true
  property string topLabel: "TOP"
  property string sideLabel: "SIDE"
  property string thumbLabel: "THUMB"
  property string dragHint: ""

  signal picked(int index)

  property int hoverIndex: -1
  readonly property var fonts: Commons.Style.font

  // ------------------------------------------------------------ camera

  // 0 is the top view, 90 the left side. Pitch tilts it toward the viewer.
  property real yaw: 0
  property real pitch: 0
  property bool dragging: false
  readonly property bool sideView: root.yaw >= 45
  readonly property bool animate: Commons.Style.duration(100) > 0

  Behavior on yaw {
    enabled: !root.dragging && root.animate
    SpringAnimation { spring: 2.8; damping: 0.34; epsilon: 0.02 }
  }
  Behavior on pitch {
    enabled: !root.dragging && root.animate
    SpringAnimation { spring: 2.8; damping: 0.38; epsilon: 0.02 }
  }

  function showSide(side) {
    root.yaw = side ? 90 : 0
    root.pitch = 0
  }
  function toggleView() { root.showSide(!root.sideView) }


  // How far round to the side, eased, for the layout to follow continuously.
  readonly property real turn: {
    const t = Math.max(0, Math.min(1, root.yaw / 90))
    return t * t * (3 - 2 * t)
  }
  // The top view leaves the left third to the thumb-pad inset; the side view
  // has the whole width and moves in closer, since the shell is narrow there.
  readonly property real padWidth: Math.round(root.width * 0.36)
  // The shell is 260 units long and about 165 wide with the thumb wing (88
  // high from the side).
  readonly property real unitTop: Math.max(0.1, Math.min((root.width - root.padWidth - Commons.Style.space(12)) / 168,
                                                          (root.height - Commons.Style.space(36)) / 262))
  readonly property real unitSide: Math.max(0.1, Math.min((root.width - Commons.Style.space(24)) / 120,
                                                           (root.height - Commons.Style.space(36)) / 266))
  readonly property real unit: root.unitTop + (root.unitSide - root.unitTop) * root.turn
  readonly property real pivotX: (root.padWidth + (root.width - root.padWidth) / 2) * (1 - root.turn) + (root.width / 2) * root.turn
  readonly property real pivotY: root.height / 2 + Commons.Style.space(8)

  readonly property var model: Geo.build()
  readonly property var frame: root.computeFrame(root.yaw, root.pitch, root.unit, root.pivotX, root.pivotY)

  function computeFrame(yaw, pitch, unit, pivotX, pivotY) {
    const cam = Geo.camera(yaw, pitch, unit, pivotX, pivotY, Math.max(420, 3.2 * 260 * unit))
    const m = root.model
    const rings = []
    for (let i = 0; i < m.rings.length; i++) rings.push(Geo.projectAll(m.rings[i].points, cam))
    const meridians = []
    for (let i = 0; i < m.meridians.length; i++) meridians.push(Geo.projectAll(m.meridians[i], cam))
    const features = []
    for (let i = 0; i < m.features.length; i++)
      features.push({ index: m.features[i].index, closed: m.features[i].closed, points: Geo.projectAll(m.features[i].points, cam) })
    const nodes = {}
    for (let i = 0; i < m.nodes.length; i++) nodes[m.nodes[i].index] = Geo.project(m.nodes[i].point, cam)
    const keys = {}
    for (let i = 0; i < m.keys.length; i++) {
      const k = m.keys[i]
      const pts = Geo.projectAll(k.corners, cam)
      let x0 = 1e9, y0 = 1e9, x1 = -1e9, y1 = -1e9
      for (let c = 0; c < pts.length; c++) {
        x0 = Math.min(x0, pts[c][0]); x1 = Math.max(x1, pts[c][0])
        y0 = Math.min(y0, pts[c][1]); y1 = Math.max(y1, pts[c][1])
      }
      keys[k.index] = { points: pts, center: Geo.project(k.center, cam), x: x0, y: y0, w: x1 - x0, h: y1 - y0 }
    }
    return {
      rings: rings, meridians: meridians, features: features, nodes: nodes, keys: keys,
      top: Geo.facingTop(cam), side: Geo.facingSide(cam), depth: 130 * unit
    }
  }

  function rgba(c, a) {
    return "rgba(" + Math.round(c.r * 255) + "," + Math.round(c.g * 255) + "," + Math.round(c.b * 255) + "," + Math.max(0, Math.min(1, a)).toFixed(3) + ")"
  }
  function line(alpha) { return Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, alpha) }
  function glow(alpha) { return Qt.rgba(root.accent.r, root.accent.g, root.accent.b, alpha) }
  function isPending(index) { return root.pendingIndexes.indexOf(index) !== -1 }
  function fade(value, from, span) { return Math.max(0, Math.min(1, (value - from) / span)) }

  onFrameChanged: shell.requestPaint()
  onSelectedIndexChanged: {
    shell.requestPaint()
    // A top-shell control can't be seen from the side; turn back for it.
    if (root.sideView && Model.control(root.selectedIndex).zone !== "thumb") root.showSide(false)
  }
  onHoverIndexChanged: shell.requestPaint()
  onPendingIndexesChanged: shell.requestPaint()
  onForegroundChanged: { shell.requestPaint(); grid.requestPaint() }
  onAccentChanged: shell.requestPaint()

  // ------------------------------------------------------------ backdrop

  Canvas {
    id: grid
    anchors.fill: parent
    opacity: 0.55
    onPaint: {
      const ctx = getContext("2d")
      ctx.reset()
      const step = Math.max(8, Commons.Style.space(12))
      ctx.fillStyle = root.rgba(root.foreground, 0.16)
      for (let x = step / 2; x < width; x += step)
        for (let y = step / 2; y < height; y += step)
          ctx.fillRect(Math.round(x), Math.round(y), 1, 1)
    }
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()
  }

  // HUD corner brackets.
  Repeater {
    model: 4
    delegate: Item {
      id: corner
      required property int index
      readonly property int len: Commons.Style.space(10)
      width: corner.len
      height: corner.len
      x: corner.index % 2 === 0 ? 0 : root.width - corner.len
      y: corner.index < 2 ? 0 : root.height - corner.len
      Rectangle {
        width: corner.len; height: 1
        y: corner.index < 2 ? 0 : corner.len - 1
        color: root.line(0.45)
      }
      Rectangle {
        width: 1; height: corner.len
        x: corner.index % 2 === 0 ? 0 : corner.len - 1
        color: root.line(0.45)
      }
    }
  }

  // ------------------------------------------------------------ the shell

  Canvas {
    id: shell
    anchors.fill: parent
    renderStrategy: Canvas.Cooperative
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()

    function path(ctx, pts, closed) {
      ctx.beginPath()
      ctx.moveTo(pts[0][0], pts[0][1])
      for (let i = 1; i < pts.length; i++) ctx.lineTo(pts[i][0], pts[i][1])
      if (closed) ctx.closePath()
    }
    // Nearer lines draw brighter, so depth reads at a glance.
    function depthAlpha(pts, depth) {
      let z = 0
      for (let i = 0; i < pts.length; i++) z += pts[i][2]
      z /= Math.max(1, pts.length)
      return 0.5 + 0.5 * Math.max(0, Math.min(1, (z + depth) / (2 * depth)))
    }

    onPaint: {
      const ctx = getContext("2d")
      ctx.reset()
      const f = root.frame
      if (!f || f.rings.length === 0) return
      ctx.lineJoin = "round"
      ctx.lineCap = "round"

      // Silhouette fill, then the slices from the desk up.
      ctx.fillStyle = root.rgba(root.foreground, 0.035 + 0.02 * f.side)
      shell.path(ctx, f.rings[0], true)
      ctx.fill()
      for (let i = 0; i < f.rings.length; i++) {
        const pts = f.rings[i]
        const a = shell.depthAlpha(pts, f.depth)
        ctx.lineWidth = i === 0 ? 1.4 : 1
        ctx.strokeStyle = root.rgba(root.foreground, (i === 0 ? 0.6 : 0.1 + 0.16 * (i / f.rings.length)) * a)
        shell.path(ctx, pts, true)
        ctx.stroke()
      }

      // Meridians tie the slices into a surface.
      ctx.lineWidth = 1
      for (let i = 0; i < f.meridians.length; i++) {
        const pts = f.meridians[i]
        ctx.strokeStyle = root.rgba(root.foreground, 0.12 * shell.depthAlpha(pts, f.depth))
        shell.path(ctx, pts, false)
        ctx.stroke()
      }

      // Top-shell details: the wheel, DPI keys, button split, palm line.
      const featureAlpha = 0.22 + 0.4 * f.top
      for (let i = 0; i < f.features.length; i++) {
        const feat = f.features[i]
        const hot = feat.index >= 0 && (feat.index === root.selectedIndex || feat.index === root.hoverIndex)
        const selected = feat.index >= 0 && feat.index === root.selectedIndex
        shell.path(ctx, feat.points, feat.closed)
        if (feat.closed && (selected || hot)) {
          ctx.fillStyle = root.rgba(root.accent, selected ? 0.18 : 0.08)
          ctx.fill()
        }
        ctx.lineWidth = hot ? 1.6 : 1.1
        ctx.strokeStyle = hot ? root.rgba(root.accent, 0.95) : root.rgba(root.foreground, featureAlpha * (feat.closed ? 1.1 : 0.7))
        ctx.stroke()
      }

      // Thumb keys on the left wall, in perspective.
      const keyAlpha = 0.15 + 0.6 * f.side
      for (let i = 0; i < Geo.SIDE_KEYS.length; i++) {
        const idx = Geo.SIDE_KEYS[i].index
        const key = f.keys[idx]
        if (!key) continue
        const selected = idx === root.selectedIndex
        const hovered = idx === root.hoverIndex
        shell.path(ctx, key.points, true)
        ctx.fillStyle = selected ? root.rgba(root.accent, 0.12 + 0.16 * f.side)
          : (hovered ? root.rgba(root.foreground, 0.08) : root.rgba(root.background, 0.55 * f.side))
        ctx.fill()
        ctx.lineWidth = selected ? 2 : 1
        ctx.strokeStyle = selected ? root.rgba(root.accent, 0.4 + 0.6 * f.side)
          : (hovered ? root.rgba(root.accent, 0.7) : root.rgba(root.foreground, keyAlpha))
        ctx.stroke()
      }
    }
  }

  // ------------------------------------------------------------ turning

  MouseArea {
    id: turner
    anchors.fill: parent
    enabled: root.interactive
    hoverEnabled: true
    acceptedButtons: Qt.LeftButton
    cursorShape: turner.pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
    property real startX: 0
    property real startY: 0
    property real startYaw: 0
    property real startPitch: 0
    property real lastYaw: 0
    property real lastTime: 0
    property real velocity: 0   // degrees per millisecond
    property bool moved: false

    onPressed: function(mouse) {
      turner.startX = mouse.x
      turner.startY = mouse.y
      turner.startYaw = Geo.rubber(root.yaw, 0, 90)
      turner.startPitch = root.pitch
      turner.lastYaw = root.yaw
      turner.lastTime = Date.now()
      turner.velocity = 0
      turner.moved = false
      root.dragging = true
    }
    onPositionChanged: function(mouse) {
      if (!turner.pressed) return
      const dx = mouse.x - turner.startX
      const dy = mouse.y - turner.startY
      if (Math.abs(dx) + Math.abs(dy) > 3) turner.moved = true
      const sign = Commons.I18n.rightToLeft ? -1 : 1
      // A drag across about half the view turns it a quarter.
      const perPixel = 90 / Math.max(60, root.width * 0.5)
      root.yaw = Geo.rubber(turner.startYaw + sign * dx * perPixel, 0, 90)
      root.pitch = Geo.rubber(turner.startPitch - dy * perPixel * 0.6, -28, 28)
      const now = Date.now()
      const dt = Math.max(1, now - turner.lastTime)
      turner.velocity = turner.velocity * 0.6 + ((root.yaw - turner.lastYaw) / dt) * 0.4
      turner.lastYaw = root.yaw
      turner.lastTime = now
    }
    onReleased: {
      root.dragging = false
      if (!turner.moved) return
      // Where the flick would carry it decides the view it settles on.
      const stale = Date.now() - turner.lastTime > 80
      const carried = root.yaw + (stale ? 0 : turner.velocity * 180)
      root.showSide(carried >= 45)
    }
    onCanceled: {
      root.dragging = false
      root.showSide(root.sideView)
    }
    onDoubleClicked: root.toggleView()
  }

  // ------------------------------------------------------------ hotspots

  Repeater {
    model: Geo.TOP_NODES
    delegate: Item {
      id: node
      required property var modelData
      readonly property int buttonIndex: node.modelData.index
      readonly property var at: root.frame.nodes[node.buttonIndex]
      readonly property bool selected: root.selectedIndex === node.buttonIndex
      readonly property bool hovered: root.hoverIndex === node.buttonIndex
      readonly property int size: Math.max(7, Commons.Style.space(9))
      width: Commons.Style.space(22)
      height: Commons.Style.space(22)
      x: Math.round(node.at[0] - width / 2)
      y: Math.round(node.at[1] - height / 2)
      z: node.selected ? 3 : 2
      opacity: root.fade(root.frame.top, 0.2, 0.4)
      visible: node.opacity > 0.01

      Rectangle {
        id: ping
        anchors.centerIn: square
        width: square.width
        height: square.height
        color: "transparent"
        border.width: 1
        border.color: root.accent
        opacity: 0
        visible: node.selected
      }

      Rectangle {
        id: square
        anchors.centerIn: parent
        width: node.size
        height: node.size
        radius: Commons.Style.cornerRadius > 0 ? 2 : 0
        color: node.selected ? root.accent : (node.hovered ? root.line(0.5) : root.background)
        border.width: 1
        border.color: node.selected || node.hovered ? root.accent : root.line(0.7)
        Behavior on color { ColorAnimation { duration: Commons.Style.duration(140) } }
      }

      Rectangle {
        visible: root.isPending(node.buttonIndex)
        width: Math.max(4, Commons.Style.space(5))
        height: width
        radius: width / 2
        color: root.accent
        anchors.left: square.right
        anchors.bottom: square.top
        anchors.leftMargin: -1
        anchors.bottomMargin: -1
      }

      ParallelAnimation {
        id: pingRun
        NumberAnimation { target: ping; property: "opacity"; from: 0.9; to: 0; duration: Commons.Style.duration(280); easing.type: Easing.OutCubic }
        NumberAnimation { target: ping; property: "scale"; from: 1; to: 2.6; duration: Commons.Style.duration(280); easing.type: Easing.Bezier; easing.bezierCurve: Commons.Style.easeOut }
      }
      onSelectedChanged: if (node.selected) pingRun.restart()

      MouseArea {
        anchors.fill: parent
        enabled: root.interactive && node.opacity > 0.5
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onEntered: root.hoverIndex = node.buttonIndex
        onExited: if (root.hoverIndex === node.buttonIndex) root.hoverIndex = -1
        onClicked: root.picked(node.buttonIndex)
      }
    }
  }

  // Thumb keys: labels and hit areas over the keycaps drawn in perspective.
  Repeater {
    model: Geo.SIDE_KEYS
    delegate: Item {
      id: sideKey
      required property var modelData
      readonly property int buttonIndex: sideKey.modelData.index
      readonly property var at: root.frame.keys[sideKey.buttonIndex]
      readonly property bool selected: root.selectedIndex === sideKey.buttonIndex
      x: Math.round(sideKey.at.x)
      y: Math.round(sideKey.at.y)
      width: Math.max(1, Math.round(sideKey.at.w))
      height: Math.max(1, Math.round(sideKey.at.h))
      z: 2
      opacity: root.fade(root.frame.side, 0.35, 0.4)
      visible: sideKey.opacity > 0.01

      Text {
        anchors.centerIn: parent
        textFormat: Text.PlainText
        text: Model.control(sideKey.buttonIndex).code
        color: sideKey.selected ? root.accent : root.foreground
        font.family: root.fontFamily
        font.pixelSize: Math.max(8, Math.min(root.fonts.caption, sideKey.height * 0.62))
        font.bold: sideKey.selected
      }

      Rectangle {
        visible: root.isPending(sideKey.buttonIndex)
        width: Math.max(4, Commons.Style.space(5))
        height: width
        radius: width / 2
        color: root.accent
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: -Commons.Style.space(2)
      }

      MouseArea {
        anchors.fill: parent
        enabled: root.interactive && sideKey.opacity > 0.5
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onEntered: root.hoverIndex = sideKey.buttonIndex
        onExited: if (root.hoverIndex === sideKey.buttonIndex) root.hoverIndex = -1
        onClicked: root.picked(sideKey.buttonIndex)
      }
    }
  }

  // The selected top control's code, called out above it.
  Rectangle {
    id: tag
    readonly property var at: root.frame.nodes[root.selectedIndex] || null
    visible: tag.at !== null && tag.opacity > 0.01
    opacity: root.fade(root.frame.top, 0.35, 0.35)
    color: root.background
    border.width: 1
    border.color: root.accent
    radius: Commons.Style.cornerRadius > 0 ? 2 : 0
    width: tagText.implicitWidth + Commons.Style.space(10)
    height: tagText.implicitHeight + Commons.Style.space(4)
    x: tag.at ? Math.round(Math.max(0, Math.min(root.width - width, tag.at[0] - width / 2))) : 0
    y: tag.at ? Math.round(Math.max(Commons.Style.space(20), tag.at[1] - height - Commons.Style.space(12))) : 0
    z: 4
    Text {
      id: tagText
      anchors.centerIn: parent
      textFormat: Text.PlainText
      text: Model.control(root.selectedIndex).code
      color: root.accent
      font.family: root.fontFamily
      font.pixelSize: root.fonts.caption
      font.bold: true
      font.letterSpacing: 1.2
    }
  }

  // ------------------------------------------------------------ thumb inset

  // In the top view the thumb keys are edge-on, so an inset shows them; it
  // fades as the wall turns into view.
  Column {
    id: pad
    readonly property real gap: Commons.Style.space(4)
    readonly property real keyW: Math.floor((root.padWidth - Commons.Style.space(14) - pad.gap * 2) / 3)
    readonly property real keyH: Math.round(pad.keyW * 0.78)
    x: Commons.Style.space(10)
    y: Math.round(root.height * 0.58 - height / 2)
    spacing: pad.gap
    opacity: 1 - root.fade(root.yaw, 0, 35)
    visible: pad.opacity > 0.01
    z: 2

    Text {
      textFormat: Text.PlainText
      text: root.thumbLabel
      color: root.line(0.38)
      font.family: root.fontFamily
      font.pixelSize: root.fonts.caption
      font.letterSpacing: 1.6
    }

    Repeater {
      model: [[8, 7, 6], [5, 4, 3]]
      delegate: Row {
        id: padRow
        required property var modelData
        spacing: pad.gap
        Repeater {
          model: padRow.modelData
          delegate: Rectangle {
            id: key
            required property var modelData
            readonly property int buttonIndex: Number(key.modelData)
            readonly property bool selected: root.selectedIndex === key.buttonIndex
            readonly property bool hovered: root.hoverIndex === key.buttonIndex
            width: pad.keyW
            height: pad.keyH
            radius: Commons.Style.cornerRadius > 0 ? Commons.Style.space(4) : 0
            color: key.selected ? root.glow(0.18) : (key.hovered ? root.line(0.08) : root.line(0.03))
            border.width: key.selected ? 2 : 1
            border.color: key.selected ? root.accent : (key.hovered ? root.glow(0.7) : root.line(0.4))
            Behavior on color { ColorAnimation { duration: Commons.Style.duration(140) } }

            Text {
              anchors.centerIn: parent
              textFormat: Text.PlainText
              text: Model.control(key.buttonIndex).code
              color: key.selected ? root.accent : root.foreground
              font.family: root.fontFamily
              font.pixelSize: root.fonts.bodySmall
              font.bold: key.selected
            }

            Rectangle {
              visible: root.isPending(key.buttonIndex)
              width: Math.max(4, Commons.Style.space(5))
              height: width
              radius: width / 2
              color: root.accent
              anchors.right: parent.right
              anchors.top: parent.top
              anchors.margins: Commons.Style.space(3)
            }

            MouseArea {
              anchors.fill: parent
              enabled: root.interactive && pad.opacity > 0.5
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onEntered: root.hoverIndex = key.buttonIndex
              onExited: if (root.hoverIndex === key.buttonIndex) root.hoverIndex = -1
              onClicked: root.picked(key.buttonIndex)
            }
          }
        }
      }
    }
  }

  // ------------------------------------------------------------ chrome

  Text {
    x: Commons.Style.space(14)
    y: Commons.Style.space(6)
    z: 5
    textFormat: Text.PlainText
    text: "G604"
    color: root.line(0.38)
    font.family: root.fontFamily
    font.pixelSize: root.fonts.caption
    font.letterSpacing: 1.6
  }

  Row {
    anchors.right: parent.right
    anchors.rightMargin: Commons.Style.space(12)
    y: Commons.Style.space(4)
    z: 5
    Repeater {
      model: [false, true]
      delegate: Rectangle {
        id: seg
        required property var modelData
        readonly property bool on: root.sideView === seg.modelData
        width: segText.implicitWidth + Commons.Style.space(12)
        height: segText.implicitHeight + Commons.Style.space(4)
        color: seg.on ? root.glow(0.16) : (segMouse.containsMouse ? root.line(0.06) : root.background)
        border.width: 1
        border.color: seg.on ? root.accent : root.line(0.3)
        Text {
          id: segText
          anchors.centerIn: parent
          textFormat: Text.PlainText
          text: seg.modelData ? root.sideLabel : root.topLabel
          color: seg.on ? root.accent : root.line(0.6)
          font.family: root.fontFamily
          font.pixelSize: root.fonts.caption
          font.bold: seg.on
          font.letterSpacing: 1.2
        }
        MouseArea {
          id: segMouse
          anchors.fill: parent
          enabled: root.interactive
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          onClicked: root.showSide(seg.modelData)
        }
      }
    }
  }

  Text {
    visible: root.dragHint !== ""
    anchors.horizontalCenter: parent.horizontalCenter
    anchors.bottom: parent.bottom
    anchors.bottomMargin: Commons.Style.space(5)
    z: 5
    textFormat: Text.PlainText
    text: root.dragHint
    color: root.line(turner.containsMouse && !turner.pressed ? 0.45 : 0.22)
    font.family: root.fontFamily
    font.pixelSize: root.fonts.caption
    font.letterSpacing: 1.2
    Behavior on color { ColorAnimation { duration: Commons.Style.duration(160) } }
  }
}
