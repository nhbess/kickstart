// Formatting only. Write the sketch between this preamble and the bibliography.
// Style of writing: sketch-example.typ
// Compile from the repository root:
//   typst compile --root . paper/sketch.typ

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

// Cite as @key for [1], and @key1 @key2 @key3 for [1,2,3].
// Label every section, subsection, equation, figure, and table.
// Refer to them by label: @sec-name, @fig-name, @tab-name, @eq-name.
// Full specimen: sketch-format-example.typ

#bibliography("bibliography.bib", style: "citations.csl", title: [References])
