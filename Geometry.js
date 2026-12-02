.pragma library

// A wireframe model of the G604's shell for the rotating schematic, in design
// units: x runs left to right across the top view (0..200), y front to back
// (0..260), z is height above the desk (0..H). The shell is built from
// contour slices of the top outline, each shrunk toward the hump and lifted
// to its height, so seen from above it reads as a topographic map and seen
// from the side the slices stack into the profile.

var H = 92
var CENTER = { x: 102, y: 158 }
// Slice at height z is the outline scaled by sqrt(1 - SHRINK * (z/H)^2).
var SHRINK = 0.85
var LEVELS = 9
var MERIDIANS = 18

var OUTLINE = "M 100 8 C 142 8 170 30 176 82 L 182 168 C 186 222 160 252 112 254 C 70 256 44 238 38 202 C 35 180 22 166 15 144 C 8 120 22 102 34 97 L 38 70 C 44 28 64 8 100 8 Z"

// Flat details on the top shell, draped onto the surface when built.
var FEATURES = [
  { id: "wheel", index: 2, closed: true, d: "M 91 40 C 91 33 109 33 109 40 L 109 70 C 109 77 91 77 91 70 Z" },
  { id: "dpiUp", index: 10, closed: true, d: "M 41 48 L 50 47 L 50 67 L 40 68 Z" },
  { id: "dpiDown", index: 9, closed: true, d: "M 40 71 L 50 70 L 50 89 L 39 90 Z" },
  { id: "split", index: -1, closed: false, d: "M 100 9 L 100 34" },
  { id: "split2", index: -1, closed: false, d: "M 100 76 L 100 112" },
  { id: "palm", index: -1, closed: false, d: "M 37 104 C 80 98 130 104 179 112" }
]

// Hotspots on the top shell (x, y), lifted onto the surface when built.
var TOP_NODES = [
  { index: 0, x: 70, y: 38 },
  { index: 1, x: 136, y: 38 },
  { index: 2, x: 100, y: 52 },
  { index: 11, x: 84, y: 64 },
  { index: 12, x: 116, y: 64 },
  { index: 10, x: 45, y: 57 },
  { index: 9, x: 45, y: 79 }
]

// Thumb keys on the left wall: y along the body, z height. The upper row
// (G9 G8 G7) sits nearer the top shell, front to back.
var SIDE_KEYS = [
  { index: 8, y: 110, z: 31 }, { index: 7, y: 135, z: 32 }, { index: 6, y: 160, z: 31 },
  { index: 5, y: 112, z: 15 }, { index: 4, y: 137, z: 16 }, { index: 3, y: 162, z: 15 }
]
var KEY_LENGTH = 21
var KEY_HEIGHT = 12

function cubic(p0, p1, p2, p3, t) {
  var u = 1 - t
  return [
    u * u * u * p0[0] + 3 * u * u * t * p1[0] + 3 * u * t * t * p2[0] + t * t * t * p3[0],
    u * u * u * p0[1] + 3 * u * u * t * p1[1] + 3 * u * t * t * p2[1] + t * t * t * p3[1]
  ]
}

// Points along an absolute M/L/C/Z path. `steps` subdivides each segment.
function samplePath(d, steps) {
  var tokens = String(d).match(/[MLCZ]|-?\d*\.?\d+/g) || []
  var points = []
  var at = [0, 0]
  var start = [0, 0]
  var i = 0
  function num() { return Number(tokens[i++]) }
  while (i < tokens.length) {
    var cmd = tokens[i++]
    if (cmd === "M") {
      at = [num(), num()]
      start = at
      points.push(at)
    } else if (cmd === "L") {
      var to = [num(), num()]
      for (var s = 1; s <= steps; s++)
        points.push([at[0] + (to[0] - at[0]) * s / steps, at[1] + (to[1] - at[1]) * s / steps])
      at = to
    } else if (cmd === "C") {
      var c1 = [num(), num()], c2 = [num(), num()], end = [num(), num()]
      for (var k = 1; k <= steps; k++) points.push(cubic(at, c1, c2, end, k / steps))
      at = end
    } else if (cmd === "Z") {
      if (Math.abs(at[0] - start[0]) > 0.01 || Math.abs(at[1] - start[1]) > 0.01) points.push(start)
      at = start
    }
  }
  // Drop a closing duplicate of the first point.
  var n = points.length
  if (n > 1 && Math.abs(points[0][0] - points[n - 1][0]) < 0.01 && Math.abs(points[0][1] - points[n - 1][1]) < 0.01) points.pop()
  return points
}

function sliceFactor(z) {
  var r = z / H
  return Math.sqrt(Math.max(0, 1 - SHRINK * r * r))
}

// Distance from CENTER to the base outline in each of 360 directions.
var _radius = null
function radiusTable() {
  if (_radius) return _radius
  var pts = samplePath(OUTLINE, 24)
  var table = []
  for (var deg = 0; deg < 360; deg++) {
    var a = deg * Math.PI / 180
    var dx = Math.cos(a), dy = Math.sin(a)
    var best = 0
    for (var i = 0; i < pts.length; i++) {
      var p = pts[i], q = pts[(i + 1) % pts.length]
      // Ray from CENTER against segment p-q.
      var ex = q[0] - p[0], ey = q[1] - p[1]
      var den = dx * ey - dy * ex
      if (Math.abs(den) < 1e-9) continue
      var wx = p[0] - CENTER.x, wy = p[1] - CENTER.y
      var t = (wx * ey - wy * ex) / den
      var u = (wx * dy - wy * dx) / den
      if (t > 0 && u >= 0 && u <= 1 && t > best) best = t
    }
    table.push(best)
  }
  _radius = table
  return table
}

// Height of the shell's surface above (x, y).
function surfaceZ(x, y) {
  var dx = x - CENTER.x, dy = y - CENTER.y
  var r = Math.sqrt(dx * dx + dy * dy)
  if (r < 1e-6) return H
  var deg = Math.round(Math.atan2(dy, dx) * 180 / Math.PI)
  var R = radiusTable()[((deg % 360) + 360) % 360]
  var f = R > 0 ? Math.min(1, r / R) : 1
  var z = H * Math.sqrt(Math.max(0, (1 - f * f) / SHRINK))
  return Math.min(H, z)
}

// The left wall's x at a given length position and height.
function wallX(y, z) {
  var f = sliceFactor(z)
  var deg = 180
  // Search the left half for the direction whose boundary point lies at y.
  var table = radiusTable()
  var bestX = CENTER.x, bestErr = 1e9
  for (var d = 95; d <= 265; d++) {
    var a = d * Math.PI / 180
    var bx = CENTER.x + Math.cos(a) * table[d] * f
    var by = CENTER.y + Math.sin(a) * table[d] * f
    var err = Math.abs(by - y)
    if (err < bestErr && bx < CENTER.x) { bestErr = err; bestX = bx; deg = d }
  }
  return bestX
}

function lift(points, offset) {
  var out = []
  for (var i = 0; i < points.length; i++)
    out.push([points[i][0], points[i][1], surfaceZ(points[i][0], points[i][1]) + (offset || 0)])
  return out
}

// Everything the schematic draws, in 3D design units.
function build() {
  var base = samplePath(OUTLINE, 10)
  var rings = []
  for (var k = 0; k < LEVELS; k++) {
    var z = H * k / (LEVELS - 1)
    var f = sliceFactor(z)
    var ring = []
    for (var i = 0; i < base.length; i++)
      ring.push([CENTER.x + (base[i][0] - CENTER.x) * f, CENTER.y + (base[i][1] - CENTER.y) * f, z])
    rings.push({ level: k, z: z, points: ring })
  }
  var meridians = []
  var stride = Math.max(1, Math.floor(base.length / MERIDIANS))
  for (var m = 0; m < base.length; m += stride) {
    var line = []
    for (var r = 0; r < rings.length; r++) line.push(rings[r].points[m])
    meridians.push(line)
  }
  var features = []
  for (var j = 0; j < FEATURES.length; j++) {
    var feat = FEATURES[j]
    features.push({ id: feat.id, index: feat.index, closed: feat.closed, points: lift(samplePath(feat.d, 8), 0.6) })
  }
  var nodes = []
  for (var n = 0; n < TOP_NODES.length; n++) {
    var tn = TOP_NODES[n]
    nodes.push({ index: tn.index, point: [tn.x, tn.y, surfaceZ(tn.x, tn.y) + 1] })
  }
  var keys = []
  for (var s = 0; s < SIDE_KEYS.length; s++) {
    var key = SIDE_KEYS[s]
    var y0 = key.y - KEY_LENGTH / 2, y1 = key.y + KEY_LENGTH / 2
    var z0 = key.z - KEY_HEIGHT / 2, z1 = key.z + KEY_HEIGHT / 2
    var corners = [
      [wallX(y0, z0) - 1.2, y0, z0], [wallX(y1, z0) - 1.2, y1, z0],
      [wallX(y1, z1) - 1.2, y1, z1], [wallX(y0, z1) - 1.2, y0, z1]
    ]
    var cx = 0, cy = 0, cz = 0
    for (var c = 0; c < 4; c++) { cx += corners[c][0] / 4; cy += corners[c][1] / 4; cz += corners[c][2] / 4 }
    keys.push({ index: key.index, corners: corners, center: [cx, cy, cz] })
  }
  return { rings: rings, meridians: meridians, features: features, nodes: nodes, keys: keys }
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
  var X = (p[0] - 100) * cam.unit
  var Y = (p[1] - 130) * cam.unit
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
