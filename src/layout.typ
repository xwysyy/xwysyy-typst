// Semantic slides. Each component validates its inputs and arranges a row,
// column or single block. Rendering and v4 metadata use the same positions.
// See docs/LAYOUT.md for the public API, sizing rules and checker contract.
#import "@preview/touying:0.8.1": utils
#import "slides.typ": xwysyy-slide
#import "themes.typ": _theme-state

#let _OPTICAL-CENTER = 0.46
#let _MARGIN-TOP = 0.07
#let _MARGIN-BOT = 0.09
#let _FILL = 1.0 - _MARGIN-TOP - _MARGIN-BOT
#let _CARD-FILL-MIN = 0.60
#let _VISUAL-MIN = 0.28
#let _GAP-MIN = 0.4
#let _CARD-PAD = 0.9em
#let _STAT-SCALE-MIN = 0.6
#let _EPS-L = 0.01pt

// Preferred gap as a fraction of body height and its checker classification.
#let _MODES = (
  compact: (gap: 0.06, proximity: "compact"),
  balanced: (gap: 0.13, proximity: "medium"),
  separated: (gap: 0.22, proximity: "loose"),
)
#let _check-mode(mode) = {
  if type(mode) != str or mode not in _MODES {
    panic("unknown mode " + repr(mode) + "; use \"compact\" | \"balanced\" | \"separated\"")
  }
}

#let _tuning(comp, given, spec) = {
  for (k, v) in given {
    if k not in spec {
      panic(comp + ": unknown tuning key " + repr(k) + "; allowed: " + repr(spec.keys()))
    }
    if type(v) != float and type(v) != int {
      panic(comp + ": tuning " + repr(k) + " must be a number, got " + repr(v))
    }
    let s = spec.at(k)
    if v < s.lo or v > s.hi {
      panic(comp + ": tuning " + repr(k) + " = " + repr(v) + " outside [" + repr(s.lo) + ", " + repr(s.hi) + "]")
    }
  }
  let out = (:)
  for (k, s) in spec { out.insert(k, float(given.at(k, default: s.default))) }
  out
}

#let _require(comp, slot, v) = {
  if v == none { panic(comp + ": " + slot + " is required") }
}

#let _ROLES = (
  "main_visual", "figure", "image", "chart", "visual", "table", "formula",
  "callout", "takeaway", "option", "column", "explanation", "label",
  "metric", "text", "content", "caption",
)
#let _check-role(ctor, role) = {
  if role not in _ROLES {
    panic(ctor + ": role " + repr(role) + " is not in the closed role set " + repr(_ROLES))
  }
}

#let visual(body, fit: "stretch", role: "main_visual", reveal-from: auto) = {
  if fit not in ("stretch", "natural") {
    panic("visual: fit must be \"stretch\" or \"natural\", got " + repr(fit))
  }
  _check-role("visual", role)
  (xwysyy-item: true, kind: "visual", fit: fit, role: role, body: body, reveal-from: reveal-from)
}
#let card(body, role: "explanation", reveal-from: auto) = {
  _check-role("card", role)
  (xwysyy-item: true, kind: "card", fit: "natural", role: role, body: body, reveal-from: reveal-from)
}
#let takeaway(body, reveal-from: auto) = (
  xwysyy-item: true, kind: "takeaway", fit: "natural", role: "takeaway", body: body, reveal-from: reveal-from,
)
#let plain(body, role: "text", reveal-from: auto) = {
  _check-role("plain", role)
  (xwysyy-item: true, kind: "plain", fit: "natural", role: role, body: body, reveal-from: reveal-from)
}

// Plain content gets the slot's default kind. Keep validating marked
// dictionaries too, as they can be constructed without the helpers above.
#let _as-item(x, default-kind) = {
  if type(x) == dictionary and x.at("xwysyy-item", default: false) { x }
  else if default-kind == "visual" { visual(x, fit: "natural") }
  else if default-kind == "takeaway" { takeaway(x) }
  else { card(x) }
}

#let _painted(it) = it.kind in ("card", "takeaway")
#let _stretchy(it) = it.kind == "visual" and it.fit == "stretch"
#let _KINDS = ("visual", "card", "takeaway", "plain")

#let _item(comp, slot, x, kind: "card", stretch: true, reveal: true) = {
  let it = _as-item(x, kind)
  if it.at("kind", default: none) not in _KINDS {
    panic(comp + ": " + slot + " item kind must be one of " + repr(_KINDS)
      + ", got " + repr(it.at("kind", default: none)))
  }
  if it.at("fit", default: none) not in ("stretch", "natural") {
    panic(comp + ": " + slot + " fit must be \"stretch\" or \"natural\", got "
      + repr(it.at("fit", default: none)))
  }
  if it.at("role", default: none) not in _ROLES {
    panic(comp + ": " + slot + " role " + repr(it.at("role", default: none))
      + " is not in the closed role set " + repr(_ROLES))
  }
  if it.at("body", default: none) == none {
    panic(comp + ": " + slot + " body is required")
  }
  if not stretch and _stretchy(it) {
    panic(comp + ": " + slot + " cannot be visual(fit: \"stretch\") — this slot is "
      + "sized by its natural height; use fit: \"natural\"")
  }
  let rf = it.at("reveal-from", default: auto)
  if not reveal and rf != auto and rf != 1 {
    panic(comp + ": " + slot + " has no reveal steps; remove reveal-from")
  }
  it
}

// Relation kinds an author may declare between blocks.  Structural kinds
// (peer / caption / labels) are emitted by the components themselves.
#let _AUTHOR-RELS = ("supports", "contrast")
#let _check-relation(comp, rel) = {
  if rel not in _AUTHOR-RELS {
    panic(comp + ": relation must be one of " + repr(_AUTHOR-RELS) + ", got " + repr(rel))
  }
}

// An explicit item step takes precedence over sequential reveal.
#let _steps(comp, items, reveal) = {
  let max-step = items.len()
  items.enumerate().map(((i, it)) => {
    let rf = it.at("reveal-from", default: auto)
    if rf == auto {
      if reveal { i + 1 } else { 1 }
    } else {
      if type(rf) != int {
        panic(comp + ": reveal-from must be an integer >= 1, got " + repr(rf))
      }
      if rf < 1 or rf > max-step {
        panic(comp + ": reveal-from = " + str(rf) + " outside [1, " + str(max-step) + "]")
      }
      rf
    }
  })
}

// A fixed-width flow that exceeds its slot without gaining height could
// not wrap. For wrapped text, the payload width is the slot width.
#let _overflows-x(mu, mc, w) = mu.width > w + _EPS-L and mc.height <= mu.height + _EPS-L

// Width and x are normalized to the body. Keep lengths in the vertical
// axis until export, so placement never rounds a measured height twice.
#let _slot(comp, key, it, width, W, H, name: auto) = {
  let name = if name == auto { key } else { name }
  let base = (key: key, item: it, width: width)
  if _stretchy(it) {
    return base + (outer: H * _VISUAL-MIN, pad: 0pt, pay-w: none, pay-h: none,
      src: "declared", over-x: false)
  }
  let pad = if _painted(it) { _CARD-PAD.to-absolute() } else { 0pt }
  let w = W * width - 2 * pad
  if w <= 0pt {
    panic(comp + ": " + name + " has no room after padding; reduce the column count")
  }
  let mu = measure(it.body)
  let mc = measure(block(width: w, it.body))
  // Percent-width visuals can have zero natural width. Their payload
  // needs pixel verification. Text must measure in both dimensions.
  let fallback = mu.width < _EPS-L
  if it.kind == "visual" {
    if fallback and mu.height < _EPS-L and mc.height < _EPS-L {
      panic(comp + ": " + name + " renders empty — pass real content; percent-sized "
        + "content must be declared visual() (fit: \"stretch\")")
    }
  } else if fallback {
    panic(comp + ": " + name + " has no measurable width — spacers and empty "
      + "strings are not content, and percent-width media belongs in visual()")
  } else if mc.height < _EPS-L {
    panic(comp + ": " + name + " has no measurable height — a bare rule is "
      + "decoration, not content")
  }
  base + (
    outer: mc.height + 2 * pad, pad: pad,
    pay-w: if fallback { w } else { calc.min(mu.width, w) }, pay-h: mc.height,
    src: if fallback { "declared" } else { "measured" },
    over-x: _overflows-x(mu, mc, w),
  )
}

// Required height includes preferred gaps. Only the minimum height can
// force the group past the margins ("tight") or page ("overflow").
#let _fit(required, minimum, H, gap-ratio: 1.0) = {
  let budget = H * _FILL
  let state = if required <= budget { "normal" }
    else if minimum <= budget { "compressed" }
    else if minimum <= H { "tight" }
    else { "overflow" }
  (
    state: state, required_height_ratio: required / H, gap_ratio: gap-ratio,
    margin_deficit_ratio: calc.max(calc.min(minimum, H) - budget, 0pt) / H,
    body_overflow_ratio: calc.max(minimum - H, 0pt) / H,
  )
}

#let _column(slots, H, mode, relation, grow-cards: false) = {
  let budget = H * _FILL
  let heights = slots.map(s => s.outer)
  let body = heights.sum()
  // A caption stays close to its figure even when other gaps compress.
  let gaps = slots.slice(1).map(s => {
    if s.key == "caption" { 0.5em.to-absolute() } else { H * _MODES.at(mode).gap }
  })
  let mins = gaps.enumerate().map(((i, gap)) =>
    if slots.at(i + 1).key == "caption" { gap } else { gap * _GAP-MIN })
  let preferred = gaps.sum(default: 0pt)
  let smallest = mins.sum(default: 0pt)
  let required = body + preferred
  let minimum = body + smallest
  let y = H * _MARGIN-TOP
  if required <= budget {
    // Stretch visuals share surplus equally. Only a stack without a
    // stretch visual gives that space to cards instead.
    let grow = slots.map(s => _stretchy(s.item))
    if grow-cards and true not in grow {
      grow = slots.map(s => s.item.kind == "card")
    }
    let count = grow.filter(expands => expands).len()
    let free = budget - required
    if count > 0 and free > 0.05pt {
      for (i, expands) in grow.enumerate() {
        if expands { heights.at(i) += free * (1.0 / count) }
      }
    }
    y += calc.max(budget - (heights.sum() + preferred), 0pt) / 2
  } else if minimum <= budget {
    let t = (budget - body - smallest) / (preferred - smallest)
    gaps = gaps.enumerate().map(((i, gap)) => mins.at(i) + (gap - mins.at(i)) * t)
  } else {
    gaps = mins
    y = calc.max((H - minimum) / 2, 0pt)
  }

  let placed = ()
  for (i, s) in slots.enumerate() {
    let h = heights.at(i)
    placed.push(s + (x: (1.0 - s.width) / 2, y: y, h: h))
    y += h
    if i < gaps.len() { y += gaps.at(i) }
  }
  let ratio = if preferred > 0pt { gaps.sum() / preferred } else { 1.0 }
  (engine: "column", slots: placed, fit: _fit(required, minimum, H, gap-ratio: ratio),
   relation: relation, proximity: _MODES.at(mode).proximity, extra: (mode: mode))
}

#let _row(slots, H, gutter, relation: "peer", extra: (:)) = {
  let natural = calc.max(..slots.map(s => s.outer))
  let fit = _fit(natural, natural, H)
  let h = calc.max(natural, _CARD-FILL-MIN * H)
  let y = if fit.state == "normal" { H * _MARGIN-TOP + (H * _FILL - h) / 2 }
    else { calc.max((H - h) / 2, 0pt) }
  // All rows have equal widths except the two-cell sidebar.
  let stride = slots.first().width + gutter
  let placed = slots.enumerate().map(((i, s)) => s + (x: i * stride, y: y, h: h))
  (engine: "row", slots: placed, fit: fit, relation: relation, proximity: "gutter", extra: extra)
}

#let _column-width(comp, n, gutter, unit) = {
  let w = (1.0 - gutter * (n - 1)) / n
  if w <= 0.0 {
    panic(comp + ": gutter " + repr(gutter) + " leaves no width for " + repr(n) + " " + unit)
  }
  w
}

#let _frame-mark(sid, self, size) = {
  let pos = here().position()
  [#metadata((
    schema: "xwysyy-frame/v2",
    id: sid,
    step: self.subslide,
    steps: self.repeat,
    page: pos.page,
    handout: self.handout,
    body: (x: pos.x.pt(), y: pos.y.pt(), w: size.width.pt(), h: size.height.pt()),
    page_size: (w: page.width.pt(), h: page.height.pt()),
  )) <xwysyy-frame>]
}

// Touying resolves ranges, negative indices and fallback steps before calling
// the slide body. A selected handout may end before the last reveal.
#let _last-rendered(self) = self.subslide == if self.handout {
  self.rendered-subslides.last()
} else { self.repeat }

// Preserve the original step count and the complete logical layout. Record
// the resolved selection once when it differs from the default last step.
#let _emit(id, archetype, engine, self, objects, relations, fit, extra) = [
  #if self.handout and self.rendered-subslides != (self.repeat,) {
    extra.insert("handout_steps", self.rendered-subslides)
  }
  #metadata((
    schema: "xwysyy-slide-layout/v4",
    id: id,
    archetype: archetype,
    layout_engine: engine,
    page: here().position().page,
    frame_count: self.repeat,
    coordinate_system: "normalized-slide-body",
    objects: objects,
    relations: relations,
    fit: fit,
    extra: extra,
  )) <xwysyy-slide-layout>
]

// Debug overlay: solid rect = frame, dashed rect = payload bbox.
#let _debug-palette = (
  rgb("#d7263d"), rgb("#2e86ab"), rgb("#4f772d"),
  rgb("#7b2cbf"), rgb("#f77f00"), rgb("#006d77"),
)
#let _debug-layer(objects, W, H) = {
  for (i, o) in objects.enumerate() {
    let c = _debug-palette.at(calc.rem(i, _debug-palette.len()))
    let f = o.frame
    place(top + left, dx: W * f.x, dy: H * f.y, rect(
      width: W * f.w, height: H * f.h,
      stroke: (paint: c, thickness: 0.7pt), fill: c.transparentize(93%),
    ))
    if o.sizing.y == "natural" or o.sizing.x == "natural" {
      let p = o.payload
      place(top + left, dx: W * p.x, dy: H * p.y, rect(
        width: W * p.w, height: H * p.h,
        stroke: (paint: c, thickness: 0.5pt, dash: "dashed"),
      ))
    }
    place(top + left, dx: W * f.x + 0.2em, dy: H * f.y + 0.12em,
      text(fill: c, size: 0.5em, weight: "bold", o.id))
  }
}

// Layout metadata uses the same slot, paint and alignment as the renderer.
// Stretch dimensions are declared. Never clamp an overflowing payload height.
#let _object(id, s, step, fill, W, H) = {
  let frame = (x: s.x, y: s.y / H, w: s.width, h: s.h / H)
  let px = s.pad / W
  let py = s.pad / H
  let iw = calc.max(frame.w - 2 * px, 0.0)
  let ih = calc.max(frame.h - 2 * py, 0.0)
  let stretch = _stretchy(s.item)
  let sizing = if stretch { "stretch" } else { "natural" }
  let w = if stretch { iw } else { calc.min(s.pay-w / W, iw) }
  let h = if stretch { ih } else { s.pay-h / H }
  let x = frame.x + px
  let y = frame.y + py
  if not _painted(s.item) or s.at("centered", default: false) {
    x += (iw - w) / 2
  }
  if s.at("valign", default: horizon) != top { y += (ih - h) / 2 }
  (
    id: id, object_kind: s.item.kind, semantic_role: s.item.role,
    frame: frame, preferred: (w: frame.w, h: s.outer / H),
    payload: (x: x, y: y, w: w, h: h),
    paint: if _painted(s.item) { frame },
    paint_fill: if _painted(s.item) { fill.to-hex() },
    payload_source: s.src, overflow_x: s.over-x,
    sizing: (x: sizing, y: sizing), visible_from: step,
  )
}

#let _render(s, W, fill) = {
  let w = W * s.width
  let valign = s.at("valign", default: horizon)
  if s.key == "caption" {
    block(width: w, align(center, s.item.body))
  } else if _painted(s.item) {
    block(width: w, height: s.h, fill: fill, inset: _CARD-PAD, radius: 0.4em,
      align(valign, s.item.body))
  } else {
    block(width: w, height: s.h, align(center + valign, s.item.body))
  }
}

#let _relations(plan, objects) = {
  let column = plan.engine == "column"
  objects.slice(1).enumerate().map(((i, obj)) => {
    let caption = plan.slots.at(i + 1).key == "caption"
    (
      from: objects.at(i).id, to: obj.id,
      kind: if caption { "caption" } else { plan.relation },
      axis: if column { "vertical" } else { "horizontal" },
      desired_proximity: if caption { "tight" } else { plan.proximity },
    )
  })
}

// Each step reserves the same space. Frame mappings use physical pages,
// while ids use the logical slide counter and survive handout selection.
#let _component(kind, title, id, steps, debug, tuning, arrange) = {
  xwysyy-slide(title: title, repeat: calc.max(..steps), self => context {
    let theme = _theme-state.get()
    layout(size => {
      let W = size.width
      let H = size.height
      let sid = if id == auto { kind + "@s" + str(utils.slide-counter.get().first()) } else { id }
      _frame-mark(sid, self, size)
      let plan = arrange(W, H, theme)
      let last = _last-rendered(self)
      let objects = ()
      for (i, s) in plan.slots.enumerate() {
        let step = steps.at(i)
        let fill = s.at("fill", default: theme.skyll)
        let body = _render(s, W, fill)
        place(top + left, dx: W * s.x, dy: s.y,
          if step == 1 { body } else { utils.uncover(self: self, str(step) + "-", body) })
        if last {
          objects.push(_object(sid + ":" + s.key, s, step, fill, W, H))
        }
      }
      if last {
        let extra = plan.extra + (tuned: tuning.len() > 0)
        _emit(sid, kind, plan.engine, self, objects, _relations(plan, objects), plan.fit, extra)
        if debug { _debug-layer(objects, W, H) }
      }
    })
  })
}

// Public components

#let duo-slide(
  title: auto, id: auto, top: none, bottom: none,
  mode: "balanced", relation: "supports", reveal: false, debug: false, tuning: (:),
) = {
  _check-mode(mode)
  _check-relation("duo-slide", relation)
  _require("duo-slide", "top", top)
  _require("duo-slide", "bottom", bottom)
  let tn = _tuning("duo-slide", tuning, (
    "top-width": (default: 0.82, lo: 0.3, hi: 0.95),
    "bottom-width": (default: 0.74, lo: 0.3, hi: 0.95),
  ))
  let a = _item("duo-slide", "top", top, kind: "visual")
  let b = _item("duo-slide", "bottom", bottom)
  let steps = _steps("duo-slide", (a, b), reveal)
  _component("duo", title, id, steps, debug, tuning, (W, H, theme) => {
    _column((
      _slot("duo-slide", "top", a, tn.top-width, W, H),
      _slot("duo-slide", "bottom", b, tn.bottom-width, W, H),
    ), H, mode, relation)
  })
}

#let stack-slide(
  title: auto, id: auto, items: (), relation: "supports", mode: "balanced",
  reveal: false, debug: false, tuning: (:),
) = {
  _check-mode(mode)
  _check-relation("stack-slide", relation)
  let tn = _tuning("stack-slide", tuning, (
    width: (default: 0.82, lo: 0.3, hi: 0.95),
  ))
  if items.len() == 0 { panic("stack-slide: items is empty") }
  let name(i) = "items[" + str(i) + "]"
  let blocks = items.enumerate().map(((i, x)) => _item("stack-slide", name(i), x))
  let steps = _steps("stack-slide", blocks, reveal)
  _component("stack", title, id, steps, debug, tuning, (W, H, theme) => {
    let slots = blocks.enumerate().map(((i, it)) =>
      _slot("stack-slide", str(i), it, tn.width, W, H, name: name(i)))
    _column(slots, H, mode, relation, grow-cards: true)
  })
}

// Focus keeps its natural height and uses an optical center within the margins.
#let focus-slide(title: auto, id: auto, body: none, debug: false, tuning: (:)) = {
  _require("focus-slide", "body", body)
  let tn = _tuning("focus-slide", tuning, (
    width: (default: 0.76, lo: 0.3, hi: 0.95),
    center-y: (default: _OPTICAL-CENTER, lo: 0.30, hi: 0.70),
  ))
  let it = _item("focus-slide", "body", body, stretch: false, reveal: false)
  _component("focus", title, id, (1,), debug, tuning, (W, H, theme) => {
    let s = _slot("focus-slide", "focus", it, tn.width, W, H, name: "body")
    let fit = _fit(s.outer, s.outer, H)
    let hr = s.outer / H
    let y = if fit.state == "normal" {
      calc.clamp(tn.center-y - hr / 2, _MARGIN-TOP, calc.max(1.0 - _MARGIN-BOT - hr, _MARGIN-TOP))
    } else { calc.max((1.0 - hr) / 2, 0.0) }
    let placed = s + (x: (1.0 - s.width) / 2, y: y * H, h: s.outer)
    (engine: "single", slots: (placed,), fit: fit, extra: (:))
  })
}

// A caption takes its figure's step and a fixed, uncompressed gap. It
// contributes to height and relations, but never adds a reveal step.
#let figure-slide(
  title: auto, id: auto, fig: none, caption: none, takeaway: none,
  mode: "balanced", reveal: false, debug: false, tuning: (:),
) = {
  _check-mode(mode)
  _require("figure-slide", "fig", fig)
  let tn = _tuning("figure-slide", tuning, (
    figure-width: (default: 0.80, lo: 0.3, hi: 0.95),
    takeaway-width: (default: 0.74, lo: 0.3, hi: 0.95),
  ))
  let figure = _item("figure-slide", "fig", fig, kind: "visual")
  let items = (figure,)
  if takeaway != none {
    items.push(_item("figure-slide", "takeaway", takeaway, kind: "takeaway", stretch: false))
  }
  let steps = _steps("figure-slide", items, reveal)
  if caption != none { steps.insert(1, steps.first()) }
  _component("figure", title, id, steps, debug, tuning, (W, H, theme) => {
    let main = _slot("figure-slide", "figure", figure, tn.figure-width, W, H, name: "fig")
    let slots = (main + (centered: true),)
    if caption != none {
      let cap = text(size: 0.85em, fill: theme.sea.lighten(12%), style: "italic", caption)
      let fw = W * tn.figure-width
      let mu = measure(cap)
      let mc = measure(block(width: fw, cap))
      slots.push((
        key: "caption", item: plain(cap, role: "caption"), width: tn.figure-width,
        outer: mc.height, pad: 0pt, pay-w: calc.min(mu.width, fw), pay-h: mc.height,
        src: "measured", over-x: _overflows-x(mu, mc, fw),
      ))
    }
    if takeaway != none {
      slots.push(_slot("figure-slide", "takeaway", items.last(), tn.takeaway-width, W, H))
    }
    _column(slots, H, mode, "supports")
  })
}

#let _gutter(comp, tuning, default: 0.04) = _tuning(comp, tuning, (
  gutter: (default: default, lo: 0.0, hi: 0.2),
)).gutter

#let grid-slide(
  title: auto, id: auto, columns: (), reveal: false, debug: false, tuning: (:),
) = {
  let gutter = _gutter("grid-slide", tuning)
  let name(i) = "columns[" + str(i) + "]"
  let blocks = columns.enumerate().map(((i, x)) =>
    _item("grid-slide", name(i), x, stretch: false))
  let n = blocks.len()
  if n < 2 {
    panic("grid-slide: needs at least 2 columns (use stack-slide or focus-slide for one block)")
  }
  let steps = _steps("grid-slide", blocks, reveal)
  _component("grid", title, id, steps, debug, tuning, (W, H, theme) => {
    let width = _column-width("grid-slide", n, gutter, "columns")
    let slots = blocks.enumerate().map(((i, it)) =>
      _slot("grid-slide", str(i), it, width, W, H, name: name(i)))
    _row(slots, H, gutter)
  })
}

#let compare-slide(
  title: auto, id: auto, left: none, right: none, reveal: false, debug: false, tuning: (:),
) = {
  _require("compare-slide", "left", left)
  _require("compare-slide", "right", right)
  let gutter = _gutter("compare-slide", tuning, default: 0.06)
  let a = _item("compare-slide", "left", left, stretch: false)
  let b = _item("compare-slide", "right", right, stretch: false)
  let steps = _steps("compare-slide", (a, b), reveal)
  _component("compare", title, id, steps, debug, tuning, (W, H, theme) => {
    let column(key, it) = _slot("compare-slide", key, it, (1.0 - gutter) / 2, W, H) + (valign: top)
    _row((column("left", a), column("right", b)), H, gutter, relation: "contrast")
  })
}

#let sidebar-slide(
  title: auto, id: auto, label: none, body: none, debug: false, tuning: (:),
) = {
  _require("sidebar-slide", "label", label)
  _require("sidebar-slide", "body", body)
  if type(label) == dictionary or type(body) == dictionary {
    panic("sidebar-slide: label and body take plain content, not typed items")
  }
  let tn = _tuning("sidebar-slide", tuning, (
    label-width: (default: 0.26, lo: 0.1, hi: 0.5),
    gutter: (default: 0.04, lo: 0.0, hi: 0.2),
  ))
  _component("sidebar", title, id, (1, 1), debug, tuning, (W, H, theme) => {
    // Keep dark code on its light chip within the dark label.
    let tab = card(role: "label", {
      set text(weight: "bold", fill: theme.paper)
      show raw: set text(fill: theme.sea)
      label
    })
    let width = 1.0 - tn.label-width - tn.gutter
    let a = _slot("sidebar-slide", "label", tab, tn.label-width, W, H)
    let b = _slot("sidebar-slide", "body", card(body, role: "content"), width, W, H)
    _row((a + (fill: theme.sea, valign: horizon + left), b), H, tn.gutter, relation: "labels")
  })
}

#let metric(value, label, reveal-from: auto) = {
  _require("metric", "value", value)
  _require("metric", "label", label)
  (xwysyy-metric: true, value: value, label: label, reveal-from: reveal-from)
}

// Both fields must measure independently. The full-width stack alone
// would hide empty labels and unbreakable values.
#let _metric-slot(i, s, width, W, theme) = {
  let pad = _CARD-PAD.to-absolute()
  let iw = W * width - 2 * pad
  if iw <= 0pt {
    panic("stat-slide: no room after padding; reduce the number of metrics")
  }
  let value-at(scale) = text(size: 2.6em * scale, weight: 700, fill: theme.sea, s.value)
  let full = value-at(1.0)
  let natural = measure(full)
  let scale = if natural.width > iw {
    calc.max(iw / natural.width, _STAT-SCALE-MIN)
  } else { 1.0 }
  let value = if scale == 1.0 { full } else { value-at(scale) }
  let label = text(size: 0.95em, fill: theme.sea.lighten(12%), s.label)
  let vm = if scale == 1.0 { natural } else { measure(value) }
  let lm = measure(label)
  let overflow(field, body, size) = {
    let constrained = measure(block(width: iw, body))
    if size.width < _EPS-L or constrained.height < _EPS-L {
      panic("stat-slide: stats[" + str(i) + "] " + field + " renders empty")
    }
    _overflows-x(size, constrained, iw)
  }
  let value-over = overflow("value", value, vm)
  let label-over = overflow("label", label, lm)
  let tile = align(center + horizon, stack(
    spacing: 0.2em, align(center, value), align(center, label),
  ))
  let h = measure(block(width: iw, tile)).height
  (
    key: str(i), item: card(tile, role: "metric"), width: width, centered: true, scale: scale,
    pad: pad, outer: h + 2 * pad, pay-w: calc.min(calc.max(vm.width, lm.width), iw),
    pay-h: h, src: "measured", over-x: value-over or label-over,
  )
}

#let stat-slide(
  title: auto, id: auto, stats: (), reveal: false, debug: false, tuning: (:),
) = {
  let n = stats.len()
  if n == 0 { panic("stat-slide: stats is empty") }
  for (i, s) in stats.enumerate() {
    if type(s) != dictionary or not s.at("xwysyy-metric", default: false) {
      panic("stat-slide: stats[" + str(i) + "] must be built with metric(value, label)")
    }
    if s.at("value", default: none) == none or s.at("label", default: none) == none {
      panic("stat-slide: stats[" + str(i) + "] must carry both value and label")
    }
  }
  let gutter = _gutter("stat-slide", tuning)
  let steps = _steps("stat-slide", stats, reveal)
  _component("stat", title, id, steps, debug, tuning, (W, H, theme) => {
    let width = _column-width("stat-slide", n, gutter, "tiles")
    let slots = stats.enumerate().map(((i, s)) => _metric-slot(i, s, width, W, theme))
    _row(slots, H, gutter, extra: (value_scales: slots.map(s => s.scale)))
  })
}
