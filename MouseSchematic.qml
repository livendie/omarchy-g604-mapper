pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import qs.Commons as Commons
import "Model.js" as Model

// Blueprint view of the G604 that can be rolled about its long axis: the top
// view shows the shell's controls plus a thumb-pad inset, the left-side view
// shows G4–G9 where they really sit. Drag across it to turn it, or use the
// TOP / SIDE switch; it settles on whichever view is nearer. Every control is
// a hit target; the selected one glows in the theme accent and staged edits
// carry a dot.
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

  // 0 is the top view, 180 the left side.
  property real yaw: 0
  readonly property bool sideView: root.yaw >= 90
  // 0..1 progress toward the side view, for the pad and layout to follow.
  readonly property real turn: Math.max(0, Math.min(1, root.yaw / 180))

  function showSide(side) {
    yawRun.stop()
    yawRun.to = side ? 180 : 0
    yawRun.start()
  }
  function toggleView() { root.showSide(!root.sideView) }

  // A top-shell control can't be seen from the side; turn back for it.
  onSelectedIndexChanged: if (root.sideView && Model.control(root.selectedIndex).zone !== "thumb") root.showSide(false)

  NumberAnimation {
    id: yawRun
    target: root
    property: "yaw"
    duration: Commons.Style.duration(260)
    easing.type: Easing.Bezier
    easing.bezierCurve: Commons.Style.easeOut
  }

  // The top view keeps the left third for the thumb-pad inset; turning to the
  // side slides the shell to the middle as the inset fades.
  readonly property real padWidth: Math.round(root.width * 0.36)
  readonly property real stageX: Math.round(root.padWidth * (1 - root.turn))
  readonly property real stageW: root.width - root.stageX
  readonly property real unit: Math.min((root.stageW - Commons.Style.space(8)) / 200, (root.height - Commons.Style.space(28)) / 260)
  readonly property real originX: (root.stageW - 200 * root.unit) / 2
  readonly property real originY: (root.height - 260 * root.unit) / 2 + Commons.Style.space(6)

  function px(x) { return root.originX + x * root.unit }
  function py(y) { return root.originY + y * root.unit }
  function line(alpha) { return Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, alpha) }
  function glow(alpha) { return Qt.rgba(root.accent.r, root.accent.g, root.accent.b, alpha) }
  function isPending(index) { return root.pendingIndexes.indexOf(index) !== -1 }
  function hot(index) { return root.selectedIndex === index || root.hoverIndex === index }

  // Hotspots on the top shell, in design units.
  readonly property var topNodes: [
    { index: 0, x: 70, y: 38 },
    { index: 1, x: 136, y: 38 },
    { index: 2, x: 100, y: 52 },
    { index: 11, x: 84, y: 64 },
    { index: 12, x: 116, y: 64 },
    { index: 10, x: 45, y: 57 },
    { index: 9, x: 45, y: 79 }
  ]
  // Thumb pad inset, as the keys sit on the mouse: G9 G8 G7 over G6 G5 G4.
  readonly property var padRows: [[8, 7, 6], [5, 4, 3]]
  // The same keys on the left side, front up: the upper row (G9 G8 G7) lies
  // toward the top shell on the right.
  readonly property var sideKeys: [
    { index: 8, x: 112, y: 104 }, { index: 7, x: 115, y: 130 }, { index: 6, x: 116, y: 156 },
    { index: 5, x: 88, y: 108 }, { index: 4, x: 90, y: 134 }, { index: 3, x: 91, y: 160 }
  ]

  // ------------------------------------------------------------ backdrop

  Canvas {
    id: grid
    anchors.fill: parent
    opacity: 0.55
    onPaint: {
      const ctx = getContext("2d")
      ctx.reset()
      const step = Math.max(8, Commons.Style.space(12))
      ctx.fillStyle = root.line(0.16)
      for (let x = step / 2; x < width; x += step)
        for (let y = step / 2; y < height; y += step)
          ctx.fillRect(Math.round(x), Math.round(y), 1, 1)
    }
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()
    Connections {
      target: root
      function onForegroundChanged() { grid.requestPaint() }
    }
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

  // Turning the view: drag anywhere that isn't a control.
  MouseArea {
    id: turner
    anchors.fill: parent
    enabled: root.interactive
    hoverEnabled: true
    acceptedButtons: Qt.LeftButton
    cursorShape: turner.pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
    property real startX: 0
    property real startYaw: 0
    property bool moved: false
    onPressed: function(mouse) {
      yawRun.stop()
      turner.startX = mouse.x
      turner.startYaw = root.yaw
      turner.moved = false
    }
    onPositionChanged: function(mouse) {
      if (!turner.pressed) return
      const dx = mouse.x - turner.startX
      if (Math.abs(dx) > 3) turner.moved = true
      const sign = Commons.I18n.rightToLeft ? -1 : 1
      root.yaw = Math.max(0, Math.min(180, turner.startYaw + sign * dx * 180 / Math.max(1, root.width * 0.7)))
    }
    onReleased: root.showSide(turner.moved ? root.yaw >= 90 : root.sideView)
    onCanceled: root.showSide(root.sideView)
    onDoubleClicked: root.toggleView()
  }

  // View label and switch.
  Text {
    x: Commons.Style.space(14)
    y: Commons.Style.space(6)
    textFormat: Text.PlainText
    text: "G604"
    color: root.line(0.38)
    font.family: root.fontFamily
    font.pixelSize: root.fonts.caption
    font.letterSpacing: 1.6
  }

  Row {
    id: viewSwitch
    anchors.right: parent.right
    anchors.rightMargin: Commons.Style.space(12)
    y: Commons.Style.space(4)
    z: 5
    spacing: 0
    Repeater {
      model: [false, true]
      delegate: Rectangle {
        id: seg
        required property var modelData
        required property int index
        readonly property bool on: root.sideView === seg.modelData
        width: segText.implicitWidth + Commons.Style.space(12)
        height: segText.implicitHeight + Commons.Style.space(4)
        color: seg.on ? root.glow(0.16) : (segMouse.containsMouse ? root.line(0.06) : "transparent")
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
    anchors.horizontalCenter: stage.horizontalCenter
    anchors.bottom: parent.bottom
    anchors.bottomMargin: Commons.Style.space(5)
    textFormat: Text.PlainText
    text: root.dragHint
    color: root.line(turner.containsMouse ? 0.45 : 0.22)
    font.family: root.fontFamily
    font.pixelSize: root.fonts.caption
    font.letterSpacing: 1.2
    Behavior on color { ColorAnimation { duration: Commons.Style.duration(160) } }
  }

  // ------------------------------------------------------------ the stage

  // Everything that turns. Rolling about the vertical axis reveals the left
  // side as the top shell turns away; the side layer is pre-turned so it
  // reads the right way round once it faces the viewer.
  Item {
    id: stage
    x: root.stageX
    width: root.stageW
    height: root.height
    transform: Rotation {
      origin.x: stage.width / 2
      origin.y: stage.height / 2
      axis { x: 0; y: 1; z: 0 }
      angle: Commons.I18n.rightToLeft ? -root.yaw : root.yaw
    }

    // ---------- top view ----------
    Item {
      id: topLayer
      anchors.fill: parent
      visible: !root.sideView

      Shape {
        x: root.originX
        y: root.originY
        width: 200
        height: 260
        scale: root.unit
        transformOrigin: Item.TopLeft
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
          strokeColor: root.line(0.55)
          strokeWidth: 1.2 / Math.max(0.1, root.unit)
          fillColor: root.line(0.035)
          joinStyle: ShapePath.RoundJoin
          PathSvg {
            path: "M 100 8 C 142 8 170 30 176 82 L 182 168 C 186 222 160 252 112 254 C 70 256 44 238 38 202 C 35 180 22 166 15 144 C 8 120 22 102 34 97 L 38 70 C 44 28 64 8 100 8 Z"
          }
        }
        ShapePath {
          strokeColor: root.line(0.32)
          strokeWidth: 1 / Math.max(0.1, root.unit)
          fillColor: "transparent"
          PathSvg { path: "M 100 9 L 100 34 M 100 76 L 100 112 M 37 104 C 80 98 130 104 179 112 M 52 104 L 56 132" }
        }
        ShapePath {
          strokeColor: root.hot(2) ? root.glow(0.9) : root.line(0.5)
          strokeWidth: 1.2 / Math.max(0.1, root.unit)
          fillColor: root.selectedIndex === 2 ? root.glow(0.14) : root.line(0.05)
          PathSvg { path: "M 91 40 C 91 33 109 33 109 40 L 109 70 C 109 77 91 77 91 70 Z" }
        }
        ShapePath {
          strokeColor: root.hot(10) ? root.glow(0.9) : root.line(0.45)
          strokeWidth: 1 / Math.max(0.1, root.unit)
          fillColor: root.selectedIndex === 10 ? root.glow(0.14) : "transparent"
          PathSvg { path: "M 41 48 L 50 47 L 50 67 L 40 68 Z" }
        }
        ShapePath {
          strokeColor: root.hot(9) ? root.glow(0.9) : root.line(0.45)
          strokeWidth: 1 / Math.max(0.1, root.unit)
          fillColor: root.selectedIndex === 9 ? root.glow(0.14) : "transparent"
          PathSvg { path: "M 40 71 L 50 70 L 50 89 L 39 90 Z" }
        }
        // Where the thumb keys sit, seen edge-on from above.
        ShapePath {
          strokeColor: root.line(0.4)
          strokeWidth: 1 / Math.max(0.1, root.unit)
          fillColor: root.line(0.05)
          PathSvg { path: "M 22 128 L 34 124 L 36 168 L 26 172 Z" }
        }
      }

      Repeater {
        model: root.topNodes
        delegate: Item {
          id: node
          required property var modelData
          readonly property int buttonIndex: node.modelData.index
          readonly property bool selected: root.selectedIndex === node.buttonIndex
          readonly property bool hovered: root.hoverIndex === node.buttonIndex
          readonly property int size: Math.max(7, Commons.Style.space(9))
          width: Commons.Style.space(22)
          height: Commons.Style.space(22)
          x: Math.round(root.px(node.modelData.x) - width / 2)
          y: Math.round(root.py(node.modelData.y) - height / 2)
          z: node.selected ? 3 : 2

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
            enabled: root.interactive
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onEntered: root.hoverIndex = node.buttonIndex
            onExited: if (root.hoverIndex === node.buttonIndex) root.hoverIndex = -1
            onClicked: root.picked(node.buttonIndex)
          }
        }
      }

      // The selected control's code, called out over the shell.
      Rectangle {
        id: tag
        readonly property var target: {
          for (let i = 0; i < root.topNodes.length; i++)
            if (root.topNodes[i].index === root.selectedIndex) return root.topNodes[i]
          return null
        }
        visible: tag.target !== null
        color: root.background
        border.width: 1
        border.color: root.accent
        radius: Commons.Style.cornerRadius > 0 ? 2 : 0
        width: tagText.implicitWidth + Commons.Style.space(10)
        height: tagText.implicitHeight + Commons.Style.space(4)
        x: tag.target ? Math.round(Math.max(0, Math.min(stage.width - width, root.px(tag.target.x) - width / 2))) : 0
        y: tag.target ? Math.round(Math.max(Commons.Style.space(20), root.py(tag.target.y) - height - Commons.Style.space(12))) : 0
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
    }

    // ---------- left side ----------
    Item {
      id: sideLayer
      anchors.fill: parent
      visible: root.sideView
      transform: Rotation {
        origin.x: sideLayer.width / 2
        axis { x: 0; y: 1; z: 0 }
        angle: 180
      }

      Shape {
        x: root.originX
        y: root.originY
        width: 200
        height: 260
        scale: root.unit
        transformOrigin: Item.TopLeft
        preferredRendererType: Shape.CurveRenderer

        // Side profile, front up: flat base on the left, the top shell's
        // hump on the right.
        ShapePath {
          strokeColor: root.line(0.55)
          strokeWidth: 1.2 / Math.max(0.1, root.unit)
          fillColor: root.line(0.035)
          joinStyle: ShapePath.RoundJoin
          PathSvg {
            path: "M 70 10 C 96 8 118 22 126 48 C 136 84 152 120 154 166 C 156 214 132 246 84 252 C 72 253 64 248 64 238 L 64 24 C 64 15 66 10 70 10 Z"
          }
        }
        // Where the top shell meets the side, the thumb groove, the feet.
        ShapePath {
          strokeColor: root.line(0.32)
          strokeWidth: 1 / Math.max(0.1, root.unit)
          fillColor: "transparent"
          PathSvg { path: "M 108 20 C 128 60 136 120 134 200 M 76 84 C 70 120 70 170 78 196 M 64 40 L 58 40 M 64 220 L 58 220" }
        }
        // Thumb rest.
        ShapePath {
          strokeColor: root.line(0.22)
          strokeWidth: 1 / Math.max(0.1, root.unit)
          fillColor: root.line(0.04)
          PathSvg { path: "M 78 92 C 96 88 126 92 130 104 L 132 176 C 124 186 96 188 80 182 Z" }
        }
        // Edge of the left click and the wheel, seen from the side.
        ShapePath {
          strokeColor: root.line(0.38)
          strokeWidth: 1 / Math.max(0.1, root.unit)
          fillColor: "transparent"
          PathSvg { path: "M 98 14 C 112 22 120 40 122 60 M 112 30 L 126 30 L 128 52 L 116 54 Z" }
        }
      }

      Repeater {
        model: root.sideKeys
        delegate: Rectangle {
          id: sideKey
          required property var modelData
          readonly property int buttonIndex: sideKey.modelData.index
          readonly property bool selected: root.selectedIndex === sideKey.buttonIndex
          readonly property bool hovered: root.hoverIndex === sideKey.buttonIndex
          width: Math.round(20 * root.unit)
          height: Math.round(22 * root.unit)
          x: Math.round(root.px(sideKey.modelData.x) - width / 2)
          y: Math.round(root.py(sideKey.modelData.y) - height / 2)
          radius: Commons.Style.cornerRadius > 0 ? Commons.Style.space(3) : 0
          color: sideKey.selected ? root.glow(0.2) : (sideKey.hovered ? root.line(0.08) : root.background)
          border.width: sideKey.selected ? 2 : 1
          border.color: sideKey.selected ? root.accent : (sideKey.hovered ? root.glow(0.7) : root.line(0.5))
          Behavior on color { ColorAnimation { duration: Commons.Style.duration(140) } }

          Text {
            anchors.centerIn: parent
            textFormat: Text.PlainText
            text: Model.control(sideKey.buttonIndex).code
            color: sideKey.selected ? root.accent : root.foreground
            font.family: root.fontFamily
            font.pixelSize: root.fonts.caption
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
            anchors.margins: Commons.Style.space(2)
          }

          MouseArea {
            anchors.fill: parent
            enabled: root.interactive
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onEntered: root.hoverIndex = sideKey.buttonIndex
            onExited: if (root.hoverIndex === sideKey.buttonIndex) root.hoverIndex = -1
            onClicked: root.picked(sideKey.buttonIndex)
          }
        }
      }
    }
  }

  // ------------------------------------------------------------ thumb inset

  // Only in the top view: it fades as the side, where the keys really are,
  // turns into view.
  Item {
    id: inset
    anchors.fill: parent
    opacity: 1 - Math.min(1, root.turn * 2)
    visible: inset.opacity > 0

    // Dashed lead from the pad to its place on the body.
    Shape {
      anchors.fill: parent
      preferredRendererType: Shape.CurveRenderer
      ShapePath {
        strokeColor: root.line(0.3)
        strokeWidth: 1
        fillColor: "transparent"
        strokeStyle: ShapePath.DashLine
        dashPattern: [3, 3]
        startX: root.padWidth - Commons.Style.space(2)
        startY: pad.y + pad.height / 2
        PathLine { x: root.stageX + root.px(14); y: root.py(148) }
      }
    }

    Column {
      id: pad
      readonly property real gap: Commons.Style.space(4)
      readonly property real keyW: Math.floor((root.padWidth - Commons.Style.space(14) - pad.gap * 2) / 3)
      readonly property real keyH: Math.round(pad.keyW * 0.78)
      x: Commons.Style.space(10)
      y: Math.round(root.py(150) - height / 2)
      spacing: pad.gap

      Text {
        textFormat: Text.PlainText
        text: root.thumbLabel
        color: root.line(0.38)
        font.family: root.fontFamily
        font.pixelSize: root.fonts.caption
        font.letterSpacing: 1.6
      }

      Repeater {
        model: root.padRows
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
                enabled: root.interactive && inset.opacity > 0.5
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
  }
}
