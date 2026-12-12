// The handout may end before all cards appear. Each card is large enough
// for the pixel checker to notice if it expects ink on a hidden card.
#import "../../xwysyy.typ": *

#show: xwysyy-pre.with(
  font: ("Liberation Serif", "Noto Serif CJK SC"),
  config-info(title: [Handout selection], author: " "),
  config-common(handout: true, handout-subslides: sys.inputs.at("steps", default: "1,3")),
)

#stack-slide(
  title: [Three steps],
  reveal: true,
  items: (
    [*Collect.* Gather the responses from the survey before doing the analysis.],
    [*Analyze.* Compare the groups and check the uncertainty in each estimate.],
    [*Report.* Summarize the results and explain the limitations of the survey.],
  ),
)
