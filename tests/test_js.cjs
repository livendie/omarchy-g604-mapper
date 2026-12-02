// Tests for Model.js and Geometry.js. Run with:  node tests/test_js.cjs
// QML's `.pragma library` line is dropped so plain Node can load the files.
const fs = require("fs")
const path = require("path")
const vm = require("vm")
const assert = require("assert")
const same = (a, b, m) => assert.strictEqual(JSON.stringify(a), JSON.stringify(b), m)

function load(file) {
  const src = fs.readFileSync(path.join(__dirname, "..", file), "utf8").replace(/^\.pragma library\s*$/m, "")
  const ctx = {}
  vm.createContext(ctx)
  vm.runInContext(src, ctx)
  return ctx
}

const M = load("Model.js")
const t = k => k, f = (k, a) => k + "(" + a + ")"
const copy = M.comboMapping([M.KEY.C, M.KEY.LEFTCTRL])
same(copy.value, [[1, 29], [1, 46], [2, 46], [2, 29]])
same(M.macroCombo(copy.value), [29, 46])
assert.strictEqual(M.mappingLabel(copy, t, f), "Ctrl + C")
assert.strictEqual(M.mappingLabel({ type: 4, value: [[1, 30], [3, 50], [2, 30]] }, t, f), "action.macro(3)")
assert.ok(M.sameMapping({ type: 3, value: 164 }, M.comboMapping([164])))
same(M.fitMapping(M.comboMapping([164]), [0, 1, 2, 3]), { type: 3, value: 164 })
assert.strictEqual(M.categoryOf({ type: 3, value: 164 }), "media")
assert.strictEqual(M.categoryOf({ type: 2, value: M.SPECIAL.dpiUp }), "dpi")
assert.strictEqual(M.categoryOf(M.comboMapping([125, 17])), "keyboard")
same(M.heldModifiers(0x04000000 | 0x02000000), [29, 42])
assert.strictEqual(M.evdevFromScanCode(46 + 8), 46)
assert.strictEqual(M.keyName(30), "A")
assert.ok(!M.supports(M.catalog()[1].actions[0], [0, 1, 2, 3]))
console.log("Model.js ok")

const G = load("Geometry.js")
const g = G.build()
// The tables were measured from photos; check they keep the real proportions
// (half-millimetre units): 130 mm long, about 82 mm across the thumb wing,
// 16 mm at the front tip and 43.8 mm at the plateau.
function planExtent(y) {
  let lo = 1e9, hi = -1e9
  const h = G.heightAt(y)
  for (let i = 0; i <= 40; i++) { const z = h * i / 40; lo = Math.min(lo, G.leftX(y, z)); hi = Math.max(hi, G.rightX(y, z)) }
  return [lo, hi]
}
let widest = 0, widestY = 0
for (let y = 0; y <= 260; y += 2) { const [lo, hi] = planExtent(y); if (hi - lo > widest) { widest = hi - lo; widestY = y } }
assert.ok(widest > 155 && widest < 172, "widest near 82 mm, got " + widest / 2 + " mm")
assert.ok(widestY > 110 && widestY < 160, "widest across the thumb wing, mid-length")
assert.ok(Math.abs(G.heightAt(0) - 32.5) < 2, "front tip about 16 mm")
let peakY = 0
for (let y = 0; y <= 260; y++) if (G.heightAt(y) > G.heightAt(peakY)) peakY = y
assert.ok(Math.abs(G.heightAt(peakY) - 87.6) < 1.5 && peakY > 100 && peakY < 170, "43.8 mm plateau behind the front third")
const front = planExtent(60), mid = planExtent(130)
assert.ok(G.crownX(130) - mid[0] > G.crownX(60) - front[0] + 20, "thumb wing stands out mid-length")
assert.ok(G.surfaceZ(G.crownX(peakY), peakY) > 85, "crown is the top")
assert.ok(G.rightX(130, 40) - G.rightX(130, 0) > 3, "right side overhangs its base")
for (const k of g.keys) {
  assert.ok(k.center[0] < G.crownX(k.center[1]) - 40, "thumb keys sit on the left wall")
  for (const c of k.corners) assert.ok(c[2] <= G.heightAt(c[1]), "keycaps stay below the top edge")
}
const side = G.camera(90, 0, 1, 0, 0, 1e9)
const top = G.camera(0, 0, 1, 0, 0, 1e9)
assert.ok(G.project(g.keys[0].center, side)[2] > 0, "left wall faces the viewer at 90 degrees")
assert.ok(G.project([G.crownX(peakY), peakY, G.H], side)[0] > G.project(g.keys[0].center, side)[0], "top shell is to the right from the side")
assert.ok(G.project([G.crownX(peakY), peakY, G.H], top)[2] > G.project([G.crownX(peakY), peakY, 0], top)[2], "top is nearer from above")
assert.ok(G.facingTop(top) === 1 && G.facingSide(side) > 0.99)
assert.strictEqual(G.rubber(50, 0, 90), 50)
assert.ok(G.rubber(150, 0, 90) < 120 && G.rubber(-60, 0, 90) > -40, "drag resists past the ends")
console.log("Geometry.js ok")
