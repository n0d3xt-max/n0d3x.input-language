// Label math and device selection for the input language widget. Kept Qt-free
// so it can be unit-tested under node (mirrors omarchy's own keyboard-layout
// model).

// Hyprland reports more than keyboards as keyboards. fcitx5 binds a virtual one
// to inject through, and the ACPI power button, lid switch and sleep key each
// arrive carrying the seat's layout list without anyone ever typing on them.
// Leave them out; what remains is keyboards.
var UNTYPED_KEYBOARDS = /^(hl-virtual-keyboard|power-button|sleep-button|lid-switch|video-bus)/

function isTypedKeyboard(name) {
  return !UNTYPED_KEYBOARDS.test(String(name || ""))
}

// Hyprland's activelayout event pairs the keyboard that switched with the
// layout it moved to. Quickshell cuts the event into that many fields, so a
// description carrying a comma of its own stays in one piece; a binding old
// enough to hand back only the raw string gets split by hand.
function eventKeyboardName(event) {
  var parts

  try {
    if (event && event.parse) parts = event.parse(2)
  } catch (error) {
  }

  if (!parts) parts = String(event && event.data ? event.data : "").split(",")

  var name = String(parts[0] || "")
  return name.indexOf("hl-virtual-keyboard") === 0 ? "" : name
}

// Every keyboard on the seat carries the same layout list unless one was given
// its own. The furthest-advanced keyboard is the one worth reading; a switch
// event naming a device settles a seat holding several outright. Using
// `switchxkblayout all` keeps every typed keyboard in step, so reading the
// furthest-advanced typed keyboard reads the seat.
function selectKeyboard(typed, namedByEvent) {
  var keyboards = typed || []

  return keyboards.find(function (keyboard) {
    return keyboard.name === namedByEvent
  }) || keyboards.reduce(function (furthest, keyboard) {
    return layoutIndex(keyboard) > layoutIndex(furthest) ? keyboard : furthest
  }, keyboards[0])
}

function layoutIndex(keyboard) {
  return (keyboard && keyboard.active_layout_index) || 0
}

// xkbcli list prints YAML pairing every layout/variant block with a `brief`
// and a `description`. Only the base block (empty variant) describes a bare
// layout code that localectl also lists as downloadable, so that is the one
// kept per layout.
//
// Returns two maps from one pass:
//   byCode:        layout code -> { code, brief, description }
//   byDescription: description -> brief (for shortLabel)
function layoutTable(text) {
  var byCode = {}
  var byDescription = {}
  var current = null

  String(text || "").split("\n").forEach(function (line) {
    var layoutMatch = line.match(/^-\s+layout:\s+'([^']+)'$/)
    if (layoutMatch) {
      current = { code: layoutMatch[1], variant: null, brief: "", description: "" }
      return
    }
    if (!current) return

    var variantMatch = line.match(/^  variant:\s*'([^']*)'$/)
    if (variantMatch) current.variant = variantMatch[1]

    var briefMatch = line.match(/^  brief:\s*'([^']+)'$/)
    if (briefMatch) current.brief = briefMatch[1]

    var descriptionMatch = line.match(/^  description:\s*(.*)$/)
    if (!descriptionMatch) return

    current.description = descriptionMatch[1].trim().replace(/^'|'$/g, "")
    if (current.variant === "" && current.description) {
      if (!byCode[current.code]) {
        byCode[current.code] = {
          code: current.code,
          brief: current.brief,
          description: current.description
        }
      }
      byDescription[current.description] = current.brief
      current = null
    }
  })

  return { byCode: byCode, byDescription: byDescription }
}

// localectl prints one downloadable xkb layout code per line.
function installedCodes(text) {
  var codes = []
  String(text || "").split("\n").forEach(function (line) {
    var code = String(line || "").replace(/^\s+|\s+$/g, "")
    if (code.length > 0) codes.push(code)
  })
  return codes
}

// The short label is the xkb brief ("en" for English (US), "uk" for Ukrainian),
// the same code GNOME shows in its own indicator. Layouts missing from the
// table fall back to their code, capped at three characters like the brief.
function shortLabel(description, briefs, fallbackCode) {
  if (!description) return ""

  var brief = (briefs || {})[description]
  var label = null
  if (typeof brief === "string" && brief.length > 0) {
    label = brief.split("-")[0]
  } else if (fallbackCode) {
    label = fallbackCode
  } else {
    label = String(description).split(/\s+/)[0]
  }
  return label.substring(0, 3).toUpperCase()
}

// Panel rows for a set of layout codes: the same shortLabel the bar shows, kept
// matching so "ACTIVE" and the bar label never disagree.
function rowsForLayouts(codes, table) {
  var byCode = (table && table.byCode) || {}
  var byDescription = (table && table.byDescription) || {}
  var textTable = table || { byCode: {}, byDescription: {} }

  return String(codes && codes.join ? codes : [])
    .split(",")
    .filter(function (code) {
      return code.length > 0
    })
    .map(function (code) {
      var info = byCode[code]
      var description = (info && info.description) || code
      return {
        code: code,
        label: shortLabel(description, byDescription, code) || code.toUpperCase().substring(0, 3),
        description: description
      }
    })
}

function joined(enabled) {
  return (enabled || []).filter(function (code) { return String(code).length > 0 }).join(",")
}

if (typeof module !== "undefined") {
  module.exports = {
    eventKeyboardName: eventKeyboardName,
    installedCodes: installedCodes,
    isTypedKeyboard: isTypedKeyboard,
    joined: joined,
    layoutTable: layoutTable,
    rowsForLayouts: rowsForLayouts,
    selectKeyboard: selectKeyboard,
    shortLabel: shortLabel
  }
}