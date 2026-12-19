// Style specimen of the formatting. No project content.
// Compile: typst compile sketch-format-example.typ
//
// Labels, and how to refer to them:
//   = Heading <sec-heading>          -> @sec-heading
//   == Subsection <sec-sub>          -> @sec-sub
//   $ ... $ <eq-one>                 -> @eq-one
//   figure/table ... <fig-one>       -> @fig-one
//   figure/table ... <tab-one>       -> @tab-one
//   @first                           -> [1]
//   @first @second @third            -> [1,2,3]
//   #note[...]                       -> In short block
//   #warning[...]                    -> red block for open work

#let today = datetime.today().display("[day] [month repr:long] [year]")

#set page(paper: "a4", margin: 2.5cm, numbering: "1")
#set text(size: 11pt)
#set par(justify: true)
#set heading(numbering: "1.1")
#set math.equation(numbering: "(1)")
#show link: underline
#show figure.caption: set text(size: 9.5pt)

#let syms(body) = block(above: 0.6em, below: 1.2em, text(fill: luma(110))[_Symbols:_ #body])
#let note(body) = block(fill: luma(240), inset: 8pt, radius: 3pt, width: 100%)[*In short.* #body]
#let warning(body) = block(fill: rgb("#f8d4d4"), inset: 8pt, radius: 3pt, width: 100%)[*Warning.* #body]

#align(center, text(16pt, weight: "bold")[Title])
#align(center, text(10pt, style: "italic")[Subtitle. State as of #today.])

= Heading <sec-heading>

One reference @first. Several references @first @second @third.
See @sec-heading, @sec-sub, @sec-more, @eq-one, @fig-one, and @tab-one.

== Subsection <sec-sub>

A subsection is labeled the same way as a section.

$ a^2 + b^2 = c^2. $ <eq-one>

#syms[$a$ and $b$ the sides; $c$ the hypotenuse.]

#figure(
  table(
    columns: 3,
    align: (left, center, center),
    stroke: none,
    table.hline(),
    [column], [value], [value],
    table.hline(stroke: 0.5pt),
    [row], [1], [2],
    [row], [3], [4],
    table.hline(),
  ),
  caption: [Table caption.],
) <tab-one>

#figure(
  rect(width: 70%, height: 3cm, stroke: 0.5pt, fill: luma(245)),
  kind: image,
  supplement: [Figure],
  caption: [Figure caption.],
) <fig-one>

#note[One or two sentences that state the point of the section.]

#warning[Something still to do: update the data, or rerun a plot.]

= Another heading <sec-more>

This section points back to @sec-sub, @eq-one, and @tab-one.

#bibliography("sketch-format-example.bib", style: "citations.csl", title: [References])
