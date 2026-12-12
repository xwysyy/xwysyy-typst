// Shared demo inputs and the pages that Sky and Sunset have in common.
#import "../xwysyy.typ": *

#let visual-ci = sys.inputs.at("visual-ci", default: "false") == "true"
#let visual-font = (if visual-ci { "Liberation Serif" } else { "Times New Roman" }, "Noto Serif CJK SC")
#let visual-code-font = (if visual-ci { "DejaVu Sans Mono" } else { "Maple Mono" }, "Noto Sans Mono CJK SC")
#let visual-date = if visual-ci { datetime(year: 2026, month: 7, day: 10) } else { datetime.today() }

#let inventory = table(
  columns: (auto, 1fr, auto, auto),
  [编号], [名称], [类型], [状态],
  table.hline(),
  [001], [苹果], [水果], [正常],
  [002], [胡萝卜], [蔬菜], [正常],
  [003], [牛奶], [饮品], [缺货],
  [004], [面包], [烘焙], [正常],
  table.hline(),
)

#let component-pages() = [
  == Textbox 与表格组合

  #textbox(
    [*分类一*

    可以在 textbox 内部嵌入简短的要点说明

    #v(0.3em)
    - 要点 A
    - 要点 B
    - 要点 C],

    [*分类二*

    也可以放入编号列表或其他结构

    #v(0.3em)
    + 步骤一
    + 步骤二
    + 步骤三],
  )

  #v(0.5em)

  #table(
    columns: (auto, auto, auto, auto, auto),
    [指标], [方案 A], [方案 B], [方案 C], [方案 D],
    table.hline(),
    [速度], [快], [中], [慢], [快],
    [成本], [高], [低], [中], [低],
    [质量], [优], [良], [优], [中],
    table.hline(),
  )

  // ═══════════════════════════════════════════
  = 特殊页面

  == 箭头与 physica 符号

  #grid(
    columns: (1fr, 1fr),
    gutter: 0.8em,
    [
      主题内置 ASCII 箭头自动替换：

      #v(0.2em)

      - `->` 右箭头：a -> b
      - `-->` 长右箭头：a --> b
      - `=>` 双线箭头：a => b
      - `==>` 长双线箭头：a ==> b
      - `|->` 映射箭头：f |-> g
    ],
    [
      physica 包提供数学简写：

      #v(0.2em)

      $ integral f(x) dd(x) $ （微分 `dd`）

      $ pdv(f, x) quad pdv(f, x, 2) $ （偏导 `pdv`）
    ],
  )
]
