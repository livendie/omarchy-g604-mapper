.pragma library

// A wireframe model of the Logitech G604's shell for the rotating schematic.
//
// Units are half millimetres: x runs left to right across the top view, y
// front (0) to back (260 = 130 mm), z is height above the desk (88 = 44 mm).
// Proportions follow the published size (130 x 80 x 45 mm) and caliper
// measurements (front width 57.7 mm, back 60.8 mm, front height 9 mm, peak
// 43.8 mm about 60% back). This is an original schematic built from those
// numbers, not a copy of any artwork.
//
// The shell is lofted from cross-sections along its length: a steep left wall
// that carries the thumb keys, a top that rolls off to the right, a thumb-rest
// wing flaring from the base on the left and a smaller one on the right. The
// drawing is made of horizontal contour slices and cross-section ribs.

var LENGTH = 260
var H = 88
// The crown runs along x = CX; the camera turns about x = MODEL_X.
var CX = 98
var MODEL_X = 92
var LEVELS = 9

// Top height along the body.
var HEIGHT = [[0, 18], [10, 30], [28, 47], [55, 62], [90, 74], [125, 82], [155, 87], [175, 88],
              [198, 84], [218, 74], [234, 58], [247, 38], [255, 20], [260, 6]]
// Half widths at the base, right and left of the crown (without the wings).
// Widest points: 57.7 mm at the front, 60.8 mm at the back, a broad round
// nose and tail.
var WIDTH_R = [[0, 0], [2, 30], [6, 43], [14, 51], [32, 56], [80, 58], [140, 59], [185, 61],
               [212, 60], [232, 56], [246, 48], [254, 37], [258, 24], [260, 0]]
var WIDTH_L = [[0, 0], [2, 28], [6, 41], [14, 49], [32, 54], [80, 55], [140, 55], [185, 57],
               [212, 56], [232, 52], [246, 45], [254, 34], [258, 22], [260, 0]]
// Base flares: the thumb rest on the left, the ring-finger rest on the right.
// Small: the widest point is only about 61 mm.
var WING_L = [[86, 0], [110, 5], [145, 8], [180, 8], [205, 5], [226, 0]]
var WING_R = [[115, 0], [150, 3], [195, 4], [222, 0]]
// Cross-section roundness: the left wall is boxy, the right rolls off.
var ROUND_L = 3.0
var ROUND_R = 1.9

// Hotspots on the top shell. x is relative to the crown, or to the left edge
// for the DPI keys ("edge"); filled in by build().
var TOP_NODES = [
  { index: 0, dx: -30, y: 52 },
  { index: 1, dx: 30, y: 52 },
  { index: 2, dx: 0, y: 37 },
  { index: 11, dx: -13, y: 37 },
  { index: 12, dx: 13, y: 37 },
  { index: 10, edge: 8, y: 36 },
  { index: 9, edge: 8, y: 60 }
]

// Thumb keys on the left wall: y along the body, z height (21–36 mm up,
// 28–74% back). The upper row (G9 G8 G7) runs front to back.
var SIDE_KEYS = [
  { index: 8, y: 96, z: 58 }, { index: 7, y: 133, z: 59 }, { index: 6, y: 170, z: 58 },
  { index: 5, y: 97, z: 43 }, { index: 4, y: 134, z: 44 }, { index: 3, y: 171, z: 43 }
]
var KEY_LENGTH = 34
var KEY_HEIGHT = 13

// Smooth interpolation through control points (Catmull–Rom, clamped ends).
function curve(points, t) {
  var n = points.length
  if (t <= points[0][0]) return points[0][1]
  if (t >= points[n - 1][0]) return points[n - 1][1]
  var i = 0
  while (i < n - 2 && t > points[i + 1][0]) i++
  var p0 = points[Math.max(0, i - 1)], p1 = points[i], p2 = points[i + 1], p3 = points[Math.min(n - 1, i + 2)]
  var u = (t - p1[0]) / (p2[0] - p1[0])
  var m1 = (p2[1] - p0[1]) / Math.max(1e-6, p2[0] - p0[0]) * (p2[0] - p1[0])
  var m2 = (p3[1] - p1[1]) / Math.max(1e-6, p3[0] - p1[0]) * (p2[0] - p1[0])
  var u2 = u * u, u3 = u2 * u
  var v = (2 * u3 - 3 * u2 + 1) * p1[1] + (u3 - 2 * u2 + u) * m1 + (-2 * u3 + 3 * u2) * p2[1] + (u3 - u2) * m2
  return Math.max(0, v)
}

function heightAt(y) { return curve(HEIGHT, y) }
function widthR(y) { return curve(WIDTH_R, y) }
function widthL(y) { return curve(WIDTH_L, y) }
function wingL(y) { return curve(WING_L, y) }
function wingR(y) { return curve(WING_R, y) }

// Super-ellipse quadrant: 1 at the base, 0 at the top.
function shape(s, n) {
  var c = Math.max(0, Math.min(1, s))
  return Math.pow(Math.max(0, 1 - Math.pow(c, n)), 1 / n)
}

function flare(z, size) { return Math.pow(Math.max(0, 1 - z / size), 1.6) }

// The shell's left and right edges at length y and height z.
function leftX(y, z) {
  var h = heightAt(y)
  return CX - widthL(y) * shape(z / Math.max(1e-6, h), ROUND_L) - wingL(y) * flare(z, 11)
}
function rightX(y, z) {
  var h = heightAt(y)
  return CX + widthR(y) * shape(z / Math.max(1e-6, h), ROUND_R) + wingR(y) * flare(z, 8)
}

// Height of the top surface above (x, y).
function surfaceZ(x, y) {
  var h = heightAt(y)
  var w = x >= CX ? widthR(y) : widthL(y)
  var n = x >= CX ? ROUND_R : ROUND_L
  if (w <= 0) return 0
  var r = Math.min(1, Math.abs(x - CX) / w)
  return h * Math.pow(Math.max(0, 1 - Math.pow(r, n)), 1 / n)
}

function drape(points, lift) {
  var out = []
  for (var i = 0; i < points.length; i++)
    out.push([points[i][0], points[i][1], surfaceZ(points[i][0], points[i][1]) + (lift || 0)])
  return out
}

function capsule(x0, x1, y0, y1, steps) {
  var r = (x1 - x0) / 2, cx = (x0 + x1) / 2
  var pts = []
  for (var i = 0; i <= steps; i++) { var a = Math.PI + Math.PI * i / steps; pts.push([cx + r * Math.cos(a), y0 + r + r * Math.sin(a)]) }
  for (var j = 0; j <= steps; j++) { var b = Math.PI * j / steps; pts.push([cx + r * Math.cos(b), y1 - r + r * Math.sin(b)]) }
  return pts
}

function across(y0, bow, inset, steps) {
  var pts = []
  var xl = CX - widthL(y0) + inset, xr = CX + widthR(y0) - inset
  for (var i = 0; i <= steps; i++) {
    var x = xl + (xr - xl) * i / steps
    var t = (x - CX) / Math.max(1, (xr - xl) / 2)
    pts.push([x, y0 + bow * (1 - t * t)])
  }
  return pts
}

function segment(x0, y0, x1, y1, steps) {
  var pts = []
  for (var i = 0; i <= steps; i++) pts.push([x0 + (x1 - x0) * i / steps, y0 + (y1 - y0) * i / steps])
  return pts
}

function edgeKey(y0, y1, inset, depth) {
  var pts = []
  var steps = 6
  for (var i = 0; i <= steps; i++) { var y = y0 + (y1 - y0) * i / steps; pts.push([CX - widthL(y) + inset, y]) }
  for (var j = steps; j >= 0; j--) { var y2 = y0 + (y1 - y0) * j / steps; pts.push([CX - widthL(y2) + inset + depth, y2]) }
  return pts
}

// The y range where the shell is taller than z (it rises to one peak).
function spanAbove(z) {
  var first = -1, last = -1
  for (var y = 0; y <= LENGTH; y += 1) {
    if (heightAt(y) > z) { if (first < 0) first = y; last = y }
  }
  return first < 0 ? null : [first, last]
}

// Everything the schematic draws, in 3D design units.
function build() {
  var rings = []
  for (var k = 0; k < LEVELS; k++) {
    var z = H * 0.985 * k / (LEVELS - 1)
    var span = spanAbove(z)
    if (!span) continue
    var stations = 40
    var right = [], left = []
    for (var s = 0; s <= stations; s++) {
      var y = span[0] + (span[1] - span[0]) * s / stations
      right.push([rightX(y, z), y, z])
      left.push([leftX(y, z), y, z])
    }
    left.reverse()
    rings.push({ level: k, z: z, points: right.concat(left) })
  }

  // Cross-section ribs, from the left base over the crown to the right base.
  var ribs = []
  var ribYs = [8, 26, 50, 76, 102, 128, 154, 180, 204, 226, 244, 254]
  for (var r = 0; r < ribYs.length; r++) {
    var ry = ribYs[r], h = heightAt(ry)
    var rib = []
    var steps = 12
    for (var a = 0; a <= steps; a++) { var za = h * Math.pow(a / steps, 0.75); rib.push([leftX(ry, za), ry, za]) }
    for (var b = steps - 1; b >= 0; b--) { var zb = h * Math.pow(b / steps, 0.75); rib.push([rightX(ry, zb), ry, zb]) }
    ribs.push(rib)
  }
  // The crown line along the top.
  var crown = []
  for (var cy = 0; cy <= LENGTH; cy += 8) crown.push([CX, cy, heightAt(cy) + 0.5])
  ribs.push(crown)

  var features = [
    { id: "wheel", index: 2, closed: true, points: drape(capsule(CX - 7, CX + 7, 20, 56, 6), 0.8) },
    { id: "toggle", index: -1, closed: true, points: drape(capsule(CX - 5, CX + 5, 62, 76, 4), 0.8) },
    { id: "dpiUp", index: 10, closed: true, points: drape(edgeKey(27, 46, 2, 10), 0.8) },
    { id: "dpiDown", index: 9, closed: true, points: drape(edgeKey(50, 70, 2, 10), 0.8) },
    { id: "splitFront", index: -1, closed: false, points: drape(segment(CX, 1, CX, 20, 6), 0.6) },
    { id: "splitBack", index: -1, closed: false, points: drape(segment(CX, 76, CX, 98, 6), 0.6) },
    { id: "buttons", index: -1, closed: false, points: drape(across(98, 6, 3, 16), 0.6) },
    { id: "cover", index: -1, closed: false, points: drape(across(196, -12, 4, 16), 0.6) }
  ]

  var nodes = []
  for (var n = 0; n < TOP_NODES.length; n++) {
    var tn = TOP_NODES[n]
    var nx = tn.edge !== undefined ? CX - widthL(tn.y) + tn.edge : CX + tn.dx
    nodes.push({ index: tn.index, point: [nx, tn.y, surfaceZ(nx, tn.y) + 1.2] })
  }

  var keys = []
  for (var q = 0; q < SIDE_KEYS.length; q++) {
    var key = SIDE_KEYS[q]
    var y0 = key.y - KEY_LENGTH / 2, y1 = key.y + KEY_LENGTH / 2
    // Keep the keycap below the top edge where the shell is lower.
    var z1 = Math.min(key.z + KEY_HEIGHT / 2, Math.min(heightAt(y0), heightAt(y1)) - 4)
    var z0 = z1 - KEY_HEIGHT
    var corners = [
      [leftX(y0, z0) - 1.5, y0, z0], [leftX(y1, z0) - 1.5, y1, z0],
      [leftX(y1, z1) - 1.5, y1, z1], [leftX(y0, z1) - 1.5, y0, z1]
    ]
    var cx = 0, czz = 0
    for (var c = 0; c < 4; c++) { cx += corners[c][0] / 4; czz += corners[c][2] / 4 }
    keys.push({ index: key.index, corners: corners, center: [cx, key.y, czz] })
  }
  return { rings: rings, meridians: ribs, features: features, nodes: nodes, keys: keys }
}

// A camera turned `yaw` degrees about the shell's long axis (0 = top view,
// 90 = left side) and tilted `pitch` degrees toward the viewer, centred on
// (pivotX, pivotY) in pixels at `unit` pixels per design unit.
function camera(yaw, pitch, unit, pivotX, pivotY, distance) {
  var a = yaw * Math.PI / 180, b = pitch * Math.PI / 180
  return { cy: Math.cos(a), sy: Math.sin(a), cp: Math.cos(b), sp: Math.sin(b),
           unit: unit, px: pivotX, py: pivotY, dist: Math.max(1, distance) }
}

// [screen x, screen y, depth toward the viewer in pixels].
function project(p, cam) {
  var X = (p[0] - MODEL_X) * cam.unit
  var Y = (p[1] - LENGTH / 2) * cam.unit
  var Z = (p[2] - H / 2) * cam.unit
  var x1 = X * cam.cy + Z * cam.sy
  var z1 = -X * cam.sy + Z * cam.cy
  var y2 = Y * cam.cp - z1 * cam.sp
  var z2 = Y * cam.sp + z1 * cam.cp
  var s = cam.dist / Math.max(1, cam.dist - z2)
  return [cam.px + x1 * s, cam.py + y2 * s, z2]
}

function projectAll(points, cam) {
  var out = []
  for (var i = 0; i < points.length; i++) out.push(project(points[i], cam))
  return out
}

// How squarely the top shell (0) or the left wall (1) faces the viewer, 0..1.
function facingTop(cam) { return Math.max(0, cam.cy * cam.cp) }
function facingSide(cam) { return Math.max(0, cam.sy * cam.cp) }

// Resistance past the ends of a drag range.
function rubber(value, low, high) {
  if (value < low) return low - (low - value) / (1 + (low - value) / 40)
  if (value > high) return high + (value - high) / (1 + (value - high) / 40)
  return value
}
