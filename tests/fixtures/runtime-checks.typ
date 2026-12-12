#import "../../xwysyy.typ": *

#show: xwysyy-pre.with(
  font: "Libertinus Serif",
  code-font: "DejaVu Sans Mono",
  config-info(title: [Regression checks], author: " "),
)

#let case = sys.inputs.at("case", default: "metrics")
#if case == "metrics" {
  // The label, not the value, exceeds the available width in the middle tile.
  stat-slide(title: [Metrics], stats: (
    metric([32], [First]),
    metric([18], box(width: 310pt)[Validation error per epoch]),
    metric([56], [Last]),
  ))
  stat-slide(title: [Wrapped labels], stats: (
    metric([32], [First]),
    metric([18], [A short sentence which can wrap normally across several lines inside a card]),
    metric([56], [Last]),
  ))
  // An absolute width is unaffected by the header's font size reduction.
  focus-slide(title: box(width: 900pt)[Fixed width], body: [Check the actual header width.])
} else if case == "rule" {
  stat-slide(stats: (metric([20], line(length: 2cm)),))
} else if case == "narrow-grid" {
  grid-slide(columns: ([Example],) * 14)
} else if case == "narrow-stat" {
  stat-slide(stats: (metric([1], [Count]),) * 14)
} else if case == "empty-body" {
  xwysyy-slide(title: [Title only])
} else if case == "dash" [
  == Inline punctuation
  Text — `one example` and $x$.

  == Next slide
  Second page.
] else if case == "arrows" {
  let reference = sys.inputs.at("reference", default: "false") == "true"
  let arrows = if reference {
    [A $arrow.l.r.double.long$ B $<=>$ C $arrow.l.double.long$ D $-->$ E $==>$ F $|->$ G]
  } else {
    [A <==> B <=> C <== D --> E ==> F |-> G]
  }
  focus-slide(title: [Arrow substitutions], body: arrows)
}
