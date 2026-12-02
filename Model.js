.pragma library

// Pure helpers for the G604 Mapper: the mouse's controls, the action catalog,
// key names, and conversion between ratbagd mappings and what the panel shows.

// ratbagd action types (libratbag-enums.h, ratbag_button_action_type).
var TYPE_NONE = 0
var TYPE_BUTTON = 1
var TYPE_SPECIAL = 2
var TYPE_KEY = 3
var TYPE_MACRO = 4
var TYPE_UNKNOWN = 1000

// ratbag_macro_event_type.
var MACRO_PRESS = 1
var MACRO_RELEASE = 2
var MACRO_WAIT = 3

// ratbag_button_action_special starts just past 1 << 30.
var SPECIAL_BASE = 1073741824
var SPECIAL = {
  doubleClick: SPECIAL_BASE + 1,
  wheelLeft: SPECIAL_BASE + 2,
  wheelRight: SPECIAL_BASE + 3,
  wheelUp: SPECIAL_BASE + 4,
  wheelDown: SPECIAL_BASE + 5,
  ratchetSwitch: SPECIAL_BASE + 6,
  dpiCycleUp: SPECIAL_BASE + 7,
  dpiCycleDown: SPECIAL_BASE + 8,
  dpiUp: SPECIAL_BASE + 9,
  dpiDown: SPECIAL_BASE + 10,
  dpiAlternate: SPECIAL_BASE + 11,
  dpiDefault: SPECIAL_BASE + 12,
  profileCycleUp: SPECIAL_BASE + 13,
  profileCycleDown: SPECIAL_BASE + 14,
  profileUp: SPECIAL_BASE + 15,
  profileDown: SPECIAL_BASE + 16,
  secondMode: SPECIAL_BASE + 17,
  batteryLevel: SPECIAL_BASE + 18
}

// The G604's controls by ratbagd button index (the same indices Piper's
// logitech-g604.svg uses). `zone` decides where the schematic draws them.
var CONTROLS = [
  { index: 0, code: "L", key: "left", zone: "top" },
  { index: 1, code: "R", key: "right", zone: "top" },
  { index: 2, code: "M", key: "middle", zone: "top" },
  { index: 3, code: "G4", key: "g4", zone: "thumb" },
  { index: 4, code: "G5", key: "g5", zone: "thumb" },
  { index: 5, code: "G6", key: "g6", zone: "thumb" },
  { index: 6, code: "G7", key: "g7", zone: "thumb" },
  { index: 7, code: "G8", key: "g8", zone: "thumb" },
  { index: 8, code: "G9", key: "g9", zone: "thumb" },
  { index: 9, code: "D−", key: "dpiDown", zone: "top" },
  { index: 10, code: "D+", key: "dpiUp", zone: "top" },
  { index: 11, code: "◂", key: "tiltLeft", zone: "top" },
  { index: 12, code: "▸", key: "tiltRight", zone: "top" }
]

function control(index) {
  for (var i = 0; i < CONTROLS.length; i++) if (CONTROLS[i].index === index) return CONTROLS[i]
  return { index: index, code: "B" + index, key: "", zone: "top" }
}

// Linux evdev key codes.
var KEY = {
  ESC: 1, TAB: 15, ENTER: 28, LEFTCTRL: 29, LEFTSHIFT: 42, LEFTALT: 56, SPACE: 57,
  C: 46, V: 47, X: 45, Z: 44, W: 17, T: 20, L: 38, F: 33, R: 19, S: 31,
  RIGHTCTRL: 97, RIGHTALT: 100, RIGHTSHIFT: 54, LEFTMETA: 125, RIGHTMETA: 126,
  PRINT: 99, HOME: 102, END: 107, PAGEUP: 104, PAGEDOWN: 109, DELETE: 111,
  LEFT: 105, RIGHT: 106, UP: 103, DOWN: 108,
  MUTE: 113, VOLUMEDOWN: 114, VOLUMEUP: 115,
  NEXTSONG: 163, PLAYPAUSE: 164, PREVIOUSSONG: 165, STOPCD: 166,
  BACK: 158, FORWARD: 159, BRIGHTNESSDOWN: 224, BRIGHTNESSUP: 225, MICMUTE: 248
}

var MODIFIERS = [29, 97, 42, 54, 56, 100, 125, 126]

function isModifier(code) {
  return MODIFIERS.indexOf(code) !== -1
}

// Modifiers sort first, in the order people write them.
function modifierRank(code) {
  if (code === 29 || code === 97) return 0
  if (code === 125 || code === 126) return 1
  if (code === 56 || code === 100) return 2
  if (code === 42 || code === 54) return 3
  return 4
}

var KEY_NAMES = (function() {
  var n = {}
  n[1] = "Esc"; n[14] = "Backspace"; n[15] = "Tab"; n[28] = "Enter"; n[57] = "Space"
  n[58] = "Caps Lock"; n[69] = "Num Lock"; n[70] = "Scroll Lock"; n[119] = "Pause"
  n[29] = "Ctrl"; n[97] = "Ctrl"; n[42] = "Shift"; n[54] = "Shift"
  n[56] = "Alt"; n[100] = "AltGr"; n[125] = "Super"; n[126] = "Super"; n[127] = "Menu"
  var digits = "1234567890"
  for (var d = 0; d < 10; d++) n[2 + d] = digits.charAt(d)
  n[12] = "-"; n[13] = "="; n[26] = "["; n[27] = "]"; n[39] = ";"; n[40] = "'"
  n[41] = "`"; n[43] = "\\"; n[51] = ","; n[52] = "."; n[53] = "/"
  var rows = [[16, "QWERTYUIOP"], [30, "ASDFGHJKL"], [44, "ZXCVBNM"]]
  for (var r = 0; r < rows.length; r++)
    for (var c = 0; c < rows[r][1].length; c++) n[rows[r][0] + c] = rows[r][1].charAt(c)
  for (var f = 0; f < 10; f++) n[59 + f] = "F" + (f + 1)
  n[87] = "F11"; n[88] = "F12"
  for (var g = 0; g < 12; g++) n[183 + g] = "F" + (13 + g)
  n[55] = "Num *"; n[74] = "Num -"; n[78] = "Num +"; n[96] = "Num Enter"; n[98] = "Num /"
  var pad = [[71, "7"], [72, "8"], [73, "9"], [75, "4"], [76, "5"], [77, "6"], [79, "1"], [80, "2"], [81, "3"], [82, "0"], [83, "."]]
  for (var p = 0; p < pad.length; p++) n[pad[p][0]] = "Num " + pad[p][1]
  n[99] = "Print"; n[102] = "Home"; n[103] = "↑"; n[104] = "Page Up"; n[105] = "←"
  n[106] = "→"; n[107] = "End"; n[108] = "↓"; n[109] = "Page Down"; n[110] = "Insert"; n[111] = "Delete"
  n[113] = "Mute"; n[114] = "Volume −"; n[115] = "Volume +"; n[248] = "Mic Mute"
  n[163] = "Next Track"; n[164] = "Play/Pause"; n[165] = "Previous Track"; n[166] = "Stop"
  n[158] = "Browser Back"; n[159] = "Browser Forward"; n[172] = "Home Page"
  n[224] = "Brightness −"; n[225] = "Brightness +"; n[140] = "Calculator"; n[150] = "Browser"
  return n
})()

function keyName(code) {
  var name = KEY_NAMES[code]
  return name !== undefined ? name : "Key " + code
}

function comboLabel(keys) {
  var parts = []
  for (var i = 0; i < keys.length; i++) parts.push(keyName(keys[i]))
  return parts.join(" + ")
}

function sortedCombo(keys) {
  var unique = []
  for (var i = 0; i < keys.length; i++) if (unique.indexOf(keys[i]) === -1) unique.push(keys[i])
  return unique.sort(function(a, b) { return modifierRank(a) - modifierRank(b) })
}

// A key combination as a ratbagd macro: press in order, release in reverse.
// libratbag's HID++ 2.0 driver stores a macro shaped like this as a plain
// key-plus-modifiers mapping in the mouse's onboard profile.
function comboMapping(keys) {
  var combo = sortedCombo(keys)
  var events = []
  for (var i = 0; i < combo.length; i++) events.push([MACRO_PRESS, combo[i]])
  for (var j = combo.length - 1; j >= 0; j--) events.push([MACRO_RELEASE, combo[j]])
  return { type: TYPE_MACRO, value: events }
}

// The keys of a macro that is just a key combination, or null.
function macroCombo(events) {
  if (!Array.isArray(events) || events.length === 0) return null
  var pressed = []
  var released = []
  var phase = 0
  for (var i = 0; i < events.length; i++) {
    var ev = events[i]
    if (!Array.isArray(ev) || ev.length !== 2) return null
    if (ev[0] === MACRO_PRESS) {
      if (phase !== 0 || pressed.indexOf(ev[1]) !== -1) return null
      pressed.push(ev[1])
    } else if (ev[0] === MACRO_RELEASE) {
      phase = 1
      if (pressed.indexOf(ev[1]) === -1 || released.indexOf(ev[1]) !== -1) return null
      released.push(ev[1])
    } else {
      return null
    }
  }
  return pressed.length > 0 && released.length === pressed.length ? pressed : null
}

// Actions offered for assignment, by category. `requires` is the ratbagd
// action type the button must support for the action to be offered.
function catalog() {
  function act(id, type, value, labelKey, glyph) {
    return { id: id, mapping: { type: type, value: value }, labelKey: labelKey, glyph: glyph || "", requires: type }
  }
  function keys(id, codes, labelKey, glyph) {
    var a = act(id, TYPE_MACRO, null, labelKey, glyph)
    a.mapping = comboMapping(codes)
    a.keys = codes
    return a
  }
  return [
    { id: "mouse", labelKey: "category.mouse", glyph: "\u{F037D}", actions: [
      act("left", TYPE_BUTTON, 1, "action.leftClick"),
      act("right", TYPE_BUTTON, 2, "action.rightClick"),
      act("middle", TYPE_BUTTON, 3, "action.middleClick"),
      act("back", TYPE_BUTTON, 4, "action.back", "\u{F004D}"),
      act("forward", TYPE_BUTTON, 5, "action.forward", "\u{F0054}"),
      act("doubleClick", TYPE_SPECIAL, SPECIAL.doubleClick, "action.doubleClick")
    ]},
    { id: "keyboard", labelKey: "category.keyboard", glyph: "\u{F030C}", recorder: true, actions: [
      keys("copy", [KEY.LEFTCTRL, KEY.C], "action.copy"),
      keys("paste", [KEY.LEFTCTRL, KEY.V], "action.paste"),
      keys("cut", [KEY.LEFTCTRL, KEY.X], "action.cut"),
      keys("undo", [KEY.LEFTCTRL, KEY.Z], "action.undo"),
      keys("redo", [KEY.LEFTCTRL, KEY.LEFTSHIFT, KEY.Z], "action.redo"),
      keys("super", [KEY.LEFTMETA], "action.super"),
      keys("closeWindow", [KEY.LEFTMETA, KEY.W], "action.closeWindow"),
      keys("altTab", [KEY.LEFTALT, KEY.TAB], "action.altTab"),
      keys("escape", [KEY.ESC], "action.escape"),
      keys("enter", [KEY.ENTER], "action.enter"),
      keys("screenshot", [KEY.PRINT], "action.screenshot"),
      keys("browserBack", [KEY.BACK], "action.browserBack"),
      keys("browserForward", [KEY.FORWARD], "action.browserForward")
    ]},
    { id: "media", labelKey: "category.media", glyph: "\u{F075A}", actions: [
      keys("playPause", [KEY.PLAYPAUSE], "action.playPause", "\u{F040E}"),
      keys("next", [KEY.NEXTSONG], "action.nextTrack", "\u{F04AD}"),
      keys("previous", [KEY.PREVIOUSSONG], "action.previousTrack", "\u{F04AE}"),
      keys("volumeUp", [KEY.VOLUMEUP], "action.volumeUp", "\u{F075D}"),
      keys("volumeDown", [KEY.VOLUMEDOWN], "action.volumeDown", "\u{F075E}"),
      keys("mute", [KEY.MUTE], "action.mute", "\u{F075F}"),
      keys("micMute", [KEY.MICMUTE], "action.micMute", "\u{F036D}")
    ]},
    { id: "dpi", labelKey: "category.dpi", glyph: "\u{F04C5}", actions: [
      act("dpiUp", TYPE_SPECIAL, SPECIAL.dpiUp, "action.dpiUp"),
      act("dpiDown", TYPE_SPECIAL, SPECIAL.dpiDown, "action.dpiDown"),
      act("dpiCycleUp", TYPE_SPECIAL, SPECIAL.dpiCycleUp, "action.dpiCycleUp"),
      act("dpiCycleDown", TYPE_SPECIAL, SPECIAL.dpiCycleDown, "action.dpiCycleDown"),
      act("dpiAlternate", TYPE_SPECIAL, SPECIAL.dpiAlternate, "action.dpiShift"),
      act("dpiDefault", TYPE_SPECIAL, SPECIAL.dpiDefault, "action.dpiDefault")
    ]},
    { id: "profile", labelKey: "category.profile", glyph: "\u{F0019}", actions: [
      act("profileCycleUp", TYPE_SPECIAL, SPECIAL.profileCycleUp, "action.profileCycle"),
      act("profileUp", TYPE_SPECIAL, SPECIAL.profileUp, "action.profileNext"),
      act("profileDown", TYPE_SPECIAL, SPECIAL.profileDown, "action.profilePrevious"),
      act("secondMode", TYPE_SPECIAL, SPECIAL.secondMode, "action.gShift"),
      act("batteryLevel", TYPE_SPECIAL, SPECIAL.batteryLevel, "action.batteryLevel")
    ]},
    { id: "scroll", labelKey: "category.scroll", glyph: "\u{F1552}", actions: [
      act("wheelUp", TYPE_SPECIAL, SPECIAL.wheelUp, "action.wheelUp"),
      act("wheelDown", TYPE_SPECIAL, SPECIAL.wheelDown, "action.wheelDown"),
      act("wheelLeft", TYPE_SPECIAL, SPECIAL.wheelLeft, "action.wheelLeft"),
      act("wheelRight", TYPE_SPECIAL, SPECIAL.wheelRight, "action.wheelRight"),
      act("ratchet", TYPE_SPECIAL, SPECIAL.ratchetSwitch, "action.ratchetSwitch")
    ]},
    { id: "off", labelKey: "category.off", glyph: "\u{F073A}", actions: [
      act("disabled", TYPE_NONE, 0, "action.disabled")
    ]}
  ]
}

// An action can be assigned when the button lists its type; key combos may
// also go in as a plain key when the button takes keys but not macros.
function supports(action, actionTypes) {
  if (!Array.isArray(actionTypes) || actionTypes.length === 0) return true
  if (action.requires === TYPE_NONE) return true
  if (actionTypes.indexOf(action.requires) !== -1) return true
  return action.requires === TYPE_MACRO && Array.isArray(action.keys) && action.keys.length === 1
    && actionTypes.indexOf(TYPE_KEY) !== -1
}

// Fit a mapping to what the button accepts (a single-key macro becomes KEY).
function fitMapping(mapping, actionTypes) {
  if (!mapping || mapping.type !== TYPE_MACRO || !Array.isArray(actionTypes) || actionTypes.length === 0) return mapping
  if (actionTypes.indexOf(TYPE_MACRO) !== -1) return mapping
  var combo = macroCombo(mapping.value)
  if (combo && combo.length === 1 && actionTypes.indexOf(TYPE_KEY) !== -1) return { type: TYPE_KEY, value: combo[0] }
  return mapping
}

function sameMapping(a, b) {
  if (!a || !b) return false
  if (a.type === TYPE_MACRO || b.type === TYPE_MACRO) {
    var ka = a.type === TYPE_KEY ? [a.value] : macroCombo(a.value)
    var kb = b.type === TYPE_KEY ? [b.value] : macroCombo(b.value)
    if (ka && kb) return sortedCombo(ka).join(",") === sortedCombo(kb).join(",")
    return a.type === b.type && JSON.stringify(a.value) === JSON.stringify(b.value)
  }
  return a.type === b.type && a.value === b.value
}

function specialKey(value) {
  for (var name in SPECIAL) if (SPECIAL[name] === value) return name
  return ""
}

var SPECIAL_LABEL_KEYS = {
  doubleClick: "action.doubleClick", wheelLeft: "action.wheelLeft", wheelRight: "action.wheelRight",
  wheelUp: "action.wheelUp", wheelDown: "action.wheelDown", ratchetSwitch: "action.ratchetSwitch",
  dpiCycleUp: "action.dpiCycleUp", dpiCycleDown: "action.dpiCycleDown", dpiUp: "action.dpiUp",
  dpiDown: "action.dpiDown", dpiAlternate: "action.dpiShift", dpiDefault: "action.dpiDefault",
  profileCycleUp: "action.profileCycle", profileCycleDown: "action.profileCycleBack",
  profileUp: "action.profileNext", profileDown: "action.profilePrevious",
  secondMode: "action.gShift", batteryLevel: "action.batteryLevel"
}

var BUTTON_LABEL_KEYS = { 1: "action.leftClick", 2: "action.rightClick", 3: "action.middleClick", 4: "action.back", 5: "action.forward" }

// What a mapping does, in words. `t(key)` translates; `fmt(key, arg)` fills %1.
function mappingLabel(mapping, t, fmt) {
  if (!mapping) return "—"
  switch (mapping.type) {
  case TYPE_NONE:
    return t("action.disabled")
  case TYPE_BUTTON:
    return BUTTON_LABEL_KEYS[mapping.value] ? t(BUTTON_LABEL_KEYS[mapping.value]) : fmt("action.mouseButton", String(mapping.value))
  case TYPE_SPECIAL: {
    var key = SPECIAL_LABEL_KEYS[specialKey(mapping.value)]
    return key ? t(key) : t("action.special")
  }
  case TYPE_KEY:
    return keyName(mapping.value)
  case TYPE_MACRO: {
    var combo = macroCombo(mapping.value)
    if (combo) return comboLabel(combo)
    return fmt("action.macro", String(Array.isArray(mapping.value) ? mapping.value.length : 0))
  }
  default:
    return t("action.unknown")
  }
}

// The category a mapping belongs to, so the editor opens on it.
function categoryOf(mapping) {
  if (!mapping) return "mouse"
  if (mapping.type === TYPE_NONE) return "off"
  if (mapping.type === TYPE_BUTTON) return "mouse"
  if (mapping.type === TYPE_SPECIAL) {
    var key = specialKey(mapping.value)
    if (key === "doubleClick") return "mouse"
    if (key.indexOf("dpi") === 0) return "dpi"
    if (key.indexOf("wheel") === 0 || key === "ratchetSwitch") return "scroll"
    return "profile"
  }
  var combo = mapping.type === TYPE_KEY ? [mapping.value] : macroCombo(mapping.value)
  var media = [KEY.PLAYPAUSE, KEY.NEXTSONG, KEY.PREVIOUSSONG, KEY.VOLUMEUP, KEY.VOLUMEDOWN, KEY.MUTE, KEY.MICMUTE]
  if (combo && combo.length === 1 && media.indexOf(combo[0]) !== -1) return "media"
  return "keyboard"
}

// Qt modifier flags held during a key press, as evdev codes.
function heldModifiers(qtModifiers) {
  var codes = []
  if (qtModifiers & 0x04000000) codes.push(KEY.LEFTCTRL)   // Qt.ControlModifier
  if (qtModifiers & 0x10000000) codes.push(KEY.LEFTMETA)   // Qt.MetaModifier
  if (qtModifiers & 0x08000000) codes.push(KEY.LEFTALT)    // Qt.AltModifier
  if (qtModifiers & 0x02000000) codes.push(KEY.LEFTSHIFT)  // Qt.ShiftModifier
  return codes
}

// Wayland reports XKB key codes, which are evdev codes offset by 8.
function evdevFromScanCode(scanCode) {
  var code = Number(scanCode) - 8
  return code > 0 && code < 768 ? code : 0
}

// Validate a snapshot from g604ctl before the UI uses it.
function sanitizeDevice(raw) {
  if (!raw || typeof raw !== "object") return null
  var profiles = []
  var list = Array.isArray(raw.profiles) ? raw.profiles.slice(0, 8) : []
  for (var i = 0; i < list.length; i++) {
    var p = list[i]
    if (!p || typeof p.path !== "string") continue
    var buttons = []
    var bl = Array.isArray(p.buttons) ? p.buttons.slice(0, 32) : []
    for (var b = 0; b < bl.length; b++) {
      var btn = bl[b]
      if (!btn || typeof btn.path !== "string") continue
      buttons.push({
        path: btn.path,
        index: Number(btn.index) | 0,
        mapping: btn.mapping && typeof btn.mapping === "object" ? btn.mapping : { type: TYPE_UNKNOWN, value: 0 },
        actionTypes: Array.isArray(btn.actionTypes) ? btn.actionTypes.slice(0, 8) : []
      })
    }
    var resolutions = []
    var rl = Array.isArray(p.resolutions) ? p.resolutions.slice(0, 8) : []
    for (var r = 0; r < rl.length; r++) {
      var res = rl[r]
      if (!res || typeof res.path !== "string") continue
      resolutions.push({ path: res.path, index: Number(res.index) | 0, dpi: Number(res.dpi) | 0, active: res.active === true, isDefault: res["default"] === true })
    }
    profiles.push({
      path: p.path,
      index: Number(p.index) | 0,
      name: String(p.name || "").slice(0, 60),
      active: p.active === true,
      disabled: p.disabled === true,
      reportRate: Number(p.reportRate) | 0,
      buttons: buttons,
      resolutions: resolutions
    })
  }
  var connection = String(raw.connection || "unknown")
  return {
    path: String(raw.path || ""),
    name: String(raw.name || "").slice(0, 80),
    model: String(raw.model || "").slice(0, 80),
    firmware: String(raw.firmware || "").slice(0, 40),
    connection: ["bluetooth", "receiver"].indexOf(connection) !== -1 ? connection : "unknown",
    profiles: profiles
  }
}
