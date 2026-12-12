#import "../xwysyy.typ": *
#import "shared.typ": visual-font, visual-code-font, visual-date, inventory, component-pages

#show: xwysyy-pre.with(
  theme: "sunset",
  font: visual-font,
  code-font: visual-code-font,
  config-info(
    title: [xwysyy 主题功能演示],
    subtitle: [Sunset 配色方案 · 组件速览],
    author: " ",
    date: visual-date,
    institution: " ",
  ),
)

#title-slide()

#outline-slide(title: [目录])

// ═══════════════════════════════════════════
= 基础排版

== 文本与强调

这是一段普通正文，用于展示#red[默认字体、字号与行距的效果]。

支持 *粗体强调*、_斜体标记_ 和 `行内代码`，也可以使用 #red[标红]、#bred[粗体标红]、#yellow[标黄]、#byellow[粗体标黄] 的写法。

#v(0.3em)

列表示例：

- 无序列表第一项
- 无序列表第二项
  - 嵌套子项 A
  - 嵌套子项 B
    - 三级嵌套
- 无序列表第三项

#v(0.3em)

+ 有序列表第一项
+ 有序列表第二项
+ 有序列表第三项

== Textbox 组件

`textbox` 是轻量文本框，浅色背景圆角矩形：

#v(0.3em)

#textbox[单个文本框：适合放置备注、引用或补充说明内容。]

#v(0.3em)

多列等高文本框：

#textbox(
  [*左侧*

  这里放置第一列的内容，可以包含任意长度的文本段落],
  [*中间*

  第二列的内容会自动与其他列等高对齐],
  [*右侧*

  每列底部会被 `lazy-v(1fr)` 自动撑齐],
)

// ═══════════════════════════════════════════
= 数据展示

== 表格样式

默认表格带有主题色表头和斑马纹行底色：

#v(0.3em)

#figure(
  inventory,
  caption: [商品库存示例表格，表头自动应用白色加粗 + 主题色底色],
)

== 代码块与数学公式

行内代码 `let x = 42` 使用主题浅色底圆角样式。

#v(0.3em)

代码块示例：

```python
def fibonacci(n):
    if n <= 1:
        return n
    return fibonacci(n - 1) + fibonacci(n - 2)
```

#v(0.5em)

数学公式（带编号）：

#set math.equation(numbering: "(1)")

$ integral_0^infinity e^(-x^2) dif x = sqrt(pi) / 2 $

$ sum_(k=0)^n binom(n, k) x^k y^(n-k) = (x + y)^n $

// ═══════════════════════════════════════════
= 页面版式

#component-pages()

#end-slide(
  title: [谢谢！],
  body: [sunset theme demo],
)
