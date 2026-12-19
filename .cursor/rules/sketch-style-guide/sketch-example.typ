// Everything done in the project so far, in one place: the goal, the
// pipeline, every method with what it outputs, every experiment with its
// results, and what they mean. Not a paper draft. Compile from the
// repository root (the figures live in data/, outside paper/):
//   typst compile --root . paper/sketch.typ
// All numbers were produced on 23 November 2026 by the scripts in src/ and
// checks/ (named in each section) or, where a section says so, by a one-off
// command not kept in the repository. Section 10 lists how to reproduce them.

#set document(title: "Neural-manifold methods on a flock")
#set page(paper: "a4", margin: 2.5cm, numbering: "1")
#set text(size: 11pt)
#set par(justify: true)
#set heading(numbering: "1.1")
#set math.equation(numbering: "(1)")
#show link: underline
#show figure.caption: set text(size: 9.5pt)

// Symbol descriptions under an equation.
#let syms(body) = block(above: 0.6em, below: 1.2em, text(fill: luma(110))[_Symbols:_ #body])
// A shaded box for the take-home message of a section.
#let takeaway(body) = block(fill: luma(240), inset: 8pt, radius: 3pt, width: 100%)[*In short.* #body]

#align(center, text(16pt, weight: "bold")[Neural-manifold methods on a flock])
#align(center, text(10pt, style: "italic")[What was done, what each method gives, and what came out. State as of 23 November 2026.])

= Summary <sec-summary>

*Goal.* Learn the methods neuroscience uses to find _neural manifolds_ (the
low-dimensional surfaces that the joint activity of many neurons stays on)
by applying them to another system whose rules we know: a flock of boids,
recorded by a grid of sensors that play the role of electrodes.

*What was done.* Four groups of simulations (from 4 runs to 2500 runs), each
read out by 100 sensors, and four methods applied to the readings: PCA,
intrinsic dimension (TwoNN and MLE), Isomap and UMAP. The methods were used
at two levels: on single _frames_ (one moment of one run) and on whole
_runs_ (each run summarized by a "behaviour fingerprint").

*What came out.*
+ _Frames of one setting form a large, shapeless cloud._ With the default
  rules, PCA needs 51 directions for 90% of the variance and the intrinsic
  dimension is about 25. Isomap and UMAP show a round blob (@sec-frames).
+ _The reason:_ a frame records where several independent groups of boids
  happen to be. That combination never repeats, so the frames fill a
  space of many dimensions and no shape appears (@sec-why).
+ _The rules change the size of that cloud_: from about 3 to about 49
  intrinsic dimensions across 125 combinations of the three rule weights
  (@sec-sweeps).
+ _Whole runs do form a clean manifold._ Summarizing each run by how
  clumped and how fast-changing it is, runs with the same rules cluster,
  similar rules lie next to each other, and all 125 rule combinations lie
  on a surface of about 2 dimensions: alignment and cohesion set where a
  run lies, separation hardly matters (@sec-runs).

#figure(
  table(
    columns: 4,
    align: (left, center, center, left),
    stroke: none,
    table.hline(),
    [what is analysed], [linear dimension \ (PCs for 90%)], [intrinsic \ dimension], [picture (Isomap, UMAP)],
    table.hline(stroke: 0.5pt),
    [frames, default rules, 100 seeds], [51], [about 25], [round cloud],
    [frames, 125 rule combinations], [20 to 86], [about 3 to 49], [one cloud, few regions],
    [whole runs, 125 rule combinations], [2], [about 2], [a bent curve],
    table.hline(),
  ),
  caption: [The main numbers. Each is explained in the section it comes from.],
) <tab-summary>

= The setup <sec-setup>

== From boids to readings <sec-readings>

#figure(
  grid(
    columns: 7,
    column-gutter: 0.8em,
    align: center + horizon,
    box(stroke: 0.5pt, inset: 6pt)[boids\ (positions)],
    $-->$,
    box(stroke: 0.5pt, inset: 6pt)[sensors\ (counts)],
    $-->$,
    box(stroke: 0.5pt, inset: 6pt)[readings $X$:\ frames $times$ sensors],
    $-->$,
    box(stroke: 0.5pt, inset: 6pt)[methods:\ PCA, ID, Isomap, UMAP],
  ),
  caption: [The pipeline. Everything right of the readings uses the readings only, so the boids can later be replaced by any other system (a cellular automaton, a spiking network).],
) <fig-pipeline>

*The system* (`src/boids.py`). $N = 400$ boids move on a 2D torus (a square
of side 100 whose opposite edges are joined). Each boid follows three
rules, each with a weight: _separation_ (move away from boids closer than 3),
_alignment_ (turn to match the heading of boids within the perception radius
8) and _cohesion_ (move toward the centre of those boids). The default
weights are separation 1.5, alignment 1, cohesion 1. A run starts from
random positions and headings set by a _seed_ (a number that fixes the
random start) and lasts 2000 steps; every step is saved. The full state of
a run at one moment is 1600 numbers: 400 boids $times$ (2 position + 2
velocity).

*The sensors* (`src/sensors.py`). A grid of $K times K = 10 times 10$ cells
tiles the torus; sensor $j$ reads how many boids are in cell $j$. One frame
(one saved step) therefore gives $S = 100$ numbers that always add up to 400.

*The readings.* For one run, the readings form a matrix

$ X in NN^(T times S), quad quad X_(t j) = "number of boids in cell" j "at frame" t. $ <eq-readings>

#syms[$NN$ the natural numbers $0, 1, 2, dots$; $T$ the number of frames
(2000); $S = K^2$ the number of sensors (100); $t$ the frame (row) index;
$j$ the sensor (column) index.]

Each row of $X$ is one frame: a point in a 100-dimensional space with one
axis per sensor. As the run goes on, the point moves and draws a
_trajectory_. The _manifold_ is the set of points such trajectories visit.
The questions are how many dimensions it has, what shape, and what
organizes it.

*Optional processing* (in `raster()` of `src/sensors.py`; all off unless a
section says otherwise): presence instead of counts (1 if any boid is in
the cell, else 0); a moving average over time; dropping the first frames
(_burn-in_); _subsampling_, keeping one frame out of every $e$ ($e$ is
called `every` in the code: $e = 1$ keeps all frames, $e = 20$ keeps frames
0, 20, 40, ...).

== The data <sec-data>

#figure(
  table(
    columns: 4,
    align: (left, left, left, left),
    stroke: none,
    table.hline(),
    [folder], [rule weights], [runs], [size],
    table.hline(stroke: 0.5pt),
    [`data/example`], [default (1.5, 1, 1)], [4 seeds], [51 MB],
    [`data/seeds100`], [default], [100 seeds (0 to 99)], [1.3 GB],
    [`data/sweep_alignment`], [alignment 0, 0.5, 1, 1.5, 2; others default], [5 $times$ 20 seeds], [1.2 GB],
    [`data/sweep3`], [each weight 0, 0.5, 1, 1.5, 2], [125 $times$ 20 seeds], [32 GB],
    table.hline(),
  ),
  caption: [Simulations. All: $N = 400$, 2D, perception radius 8, 2000 steps, every step saved. The simulator is deterministic: the default runs with seeds 0 to 19 are bit for bit the same in every folder that has them.],
) <tab-data>

#figure(
  image("/data/example/raster_k10_count_w1_b0_e1.png", width: 100%),
  caption: [The readings of the 4 example runs as rasters: sensors as rows, frames as columns, colour = boids in the cell, linear scale from 0 to the largest reading (81). Groups of boids crossing the grid show up as slanted stripes; there are several groups at once. The first few hundred frames look less ordered: the boids organize themselves from the random start.],
) <fig-raster>

= The methods <sec-methods>

All four methods take a set of points (here: frames, or later runs) and
ask about the surface they lie on.

== PCA: the linear dimension <sec-pca>

*Question.* Do the points lie on a _flat_ subspace (a line, a plane, a
higher-dimensional flat space) of few dimensions?

*How* (`src/pca.py`, with scikit-learn). PCA finds the directions along
which the points vary most:

$ C = 1 / (T - 1) (X - macron(x))^top (X - macron(x)), quad quad C v_i = lambda_i v_i. $ <eq-pca>

#syms[$macron(x)$ the mean point, subtracted from every row; $C$ the
$S times S$ covariance matrix; $v_i$ the $i$-th principal component (PC), a
direction; $lambda_i$ the variance of the points along $v_i$, largest
first.]

*Outputs.* The share of the total variance on each PC; the number of PCs
needed for 50, 90 and 99% of it (the _linear dimension_ quoted here is the
number for 90%); and the _participation ratio_

$ "PR" = (sum_i lambda_i)^2 / (sum_i lambda_i^2), $ <eq-pr>

one number for "how many PCs carry the variance" (if the variance is spread
evenly over some number of PCs and the others have none, PR equals that
number). _Checked:_ a PCA by hand (singular value decomposition) gives the
same result to $3 times 10^(-12)$ (`checks/pca_sklearn.py`).

*Limit.* A curved surface fools PCA. A circle is one-dimensional, but no
line contains it, so PCA needs two directions. A strongly curved surface of
few dimensions can need many PCs.

== Intrinsic dimension (ID): the local dimension <sec-id>

*Question.* Zoomed in until the surface looks flat, how many directions
does it have? This is not fooled by curvature: a circle has ID 1.

*How* (`src/intrinsic_dim.py`). Only the distances from each point to its
nearest other points are used. In more dimensions there is more room, so
the nearest neighbours of a point sit at more similar distances.

- _TwoNN_ (Facco et al. 2017). For every point, $mu = r_2 \/ r_1$, the
  ratio of the distances to its second and first nearest points. On a
  surface of dimension $d$ (with locally even density), the fraction of
  points with $mu > a$ is $a^(-d)$ for any $a >= 1$, so
  $ -log(1 - F(mu)) = d log mu. $ <eq-twonn>
  #syms[$F(mu)$ the fraction of points whose ratio is at most $mu$; $log$
  the natural logarithm.]
  Plotting one side against the other gives a line through the origin with
  slope $d$; the largest 10% of the ratios are left out, as in the original
  method.
- _MLE_ (Levina and Bickel 2004, averaged as MacKay and Ghahramani 2005).
  The same idea with $k = 10$ neighbours:
  $ hat(d) = (1 / T sum_(t = 1)^T L(t))^(-1), quad quad L(t) = 1 / (k - 1) sum_(j = 1)^(k - 1) log (rho_k (t)) / (rho_j (t)). $ <eq-mle>
  #syms[$hat(d)$ the estimate of $d$; $k$ the number of neighbours (not the
  grid size $K$); $rho_j (t)$ the distance from point $t$ to its $j$-th
  nearest point; $L(t)$ the average log ratio of the farthest of the $k$
  neighbours to each nearer one, about $1 \/ d$.]

_Checked_ (`checks/id_skdim.py`): on random clouds of known dimension 2, 5
and 10, TwoNN gives 1.99, 5.04 and 9.88 and the MLE 2.03, 5.03 and 9.39.
TwoNN equals the scikit-dimension package to 4 decimals; its MLE uses a
different approximation and can differ (5.51 against 7.46 on one boid data
set), so the MLE is the less certain of the two.

*The time problem.* Frames come from time series, and consecutive frames
are nearly the same. The nearest neighbour of frame $t$ is then almost
always frame $t - 1$ or $t + 1$, a neighbour along the trajectory, which is
a line, and the estimators report a dimension that is too low. Two fixes:
- _subsampling_ with step $e$ (keep one frame out of $e$);
- a _Theiler window_ $w$: when looking for the neighbours of frame $t$,
  skip the frames of the same run from $t - w$ to $t + w$ ($w = 0$ skips
  only $t$ itself). Frames of other runs are never skipped.

== Isomap and UMAP: coordinates on the curved surface <sec-embed>

*Question.* Give every point a few coordinates _on_ the surface, so that
points close along the surface get close coordinates. This is how the
neuroscience papers draw their manifolds: a ring for head direction cells
(Chaudhuri et al. 2019, with Isomap), a torus for grid cells (Gardner et
al. 2022, with UMAP).

*Isomap* (Tenenbaum, de Silva and Langford 2000; `src/embedding.py`):
+ connect every point to its $k = 10$ nearest points (a graph of short
  steps along the surface);
+ measure the distance between any two points as the shortest path through
  that graph (the _geodesic_ distance, along the surface);
+ find coordinates in $m$ dimensions whose ordinary distances match the
  geodesic ones as well as possible (classical multidimensional scaling).

_Outputs:_ $m$ coordinates per point, and the _residual variance_ for each
$m$: the share of the geodesic distances the $m$ coordinates fail to
reproduce, 1 minus the squared correlation between the two sets of
distances (computed on 1 million random pairs). Where adding coordinates
stops lowering it (the bend) is Isomap's estimate of the dimension.
Isomap keeps the distance between every pair of points in memory, so it is
run on at most 10 000 points (0.8 GB).

*UMAP* (McInnes, Healy and Melville 2018). Also starts from the nearest
points ($k = 15$), then places the points in 2 or 3 dimensions so that each
point's neighbours stay its neighbours. _Output:_ 2 or 3 coordinates per
point, for a picture. Neighbourhoods are kept; distances between far-apart
parts of the picture mean little, and it gives no dimension.

In the pictures, points are drawn in random order, so that no group always
covers another (except in @fig-sweep1-umap, made before this was fixed).

= Frames of one setting <sec-frames>

All runs here use the default rules. Each frame is one point.

== 4 runs: no stable answer <sec-4seeds>

*PCA* (`data/example`, all 8000 frames pooled). The variance is spread
thinly: PC1 carries 8.1%, the first three 21%. 46 PCs are needed for 90%
(PR 30.1). Each run alone needs 32 to 37 PCs.

*ID.* No reliable number: it depends on how the time problem is handled.

#figure(
  table(
    columns: 5,
    align: (left, center, center, center, center),
    stroke: none,
    table.hline(),
    [handling of the time problem], [frames], [TwoNN], [MLE], [],
    table.hline(stroke: 0.5pt),
    [none ($e = 1$, $w = 0$)], [8000], [4.80], [1.73], [nearest = next frame],
    [subsampling $e = 10$], [800], [8.98], [5.51], [],
    [subsampling $e = 50$], [160], [21.83], [11.26], [too few frames],
    [Theiler window $w = 10$], [8000], [15.59], [6.45], [],
    [Theiler window $w = 25$ to 400], [8000], [182 to 203], [65 to 69], [impossible: $> 100$],
    table.hline(),
  ),
  caption: [Intrinsic dimension of the 4 pooled example runs.],
) <tab-id-4>

*Isomap and UMAP.* Isomap draws a star of 4 straight arms, one per run,
ordered in time along each arm; UMAP draws separate "worms", each a stretch
of consecutive frames of one run. In the graph Isomap builds, all 80 000
links join frames of the same run at most 10 frames apart: the graph is 4
separate chains. Its residual variance (0.71, 0.34, 0.012 for 1, 2, 3
coordinates) looks like a clean dimension of 3, but 4 straight arms from
one point always need 3 coordinates; it is the number of runs minus 1.

#figure(
  grid(
    columns: 2,
    column-gutter: 0.5em,
    image("/data/example/embedding_isomap_k10_count_w1_b0_e1_none.png"),
    image("/data/example/embedding_umap_k10_count_w1_b0_e1_none.png"),
  ),
  caption: [Isomap (left) and UMAP (right) of the 8000 frames of 4 runs, coloured by time (top) and run (bottom): the pictures show the trajectories in time, not a shared surface.],
) <fig-4seeds-embed>

== Why: frames never come back <sec-why>

On seed 0 of the example: two frames 1 step apart are 7 apart (distance in
sensor space), 10 steps apart 39, 25 steps apart 79, and 50 or more steps
apart about 102, the same as two random frames. So a frame "forgets" its
past within about 50 steps. Outside a window of 25 steps, the nearest frame
is about 71 away, and the second nearest just as far ($mu approx 1.003$):
every frame is about equally far from every other one. The neighbour-based
methods (ID, Isomap, UMAP) have no real neighbourhoods to work with.

*Readings transformed* (one-off command). With presence (0/1) readings or
$log(1 + "count")$ instead of counts, the nearest frame outside the window
is still 0.64 to 0.67 of the distance between two random frames. With
presence readings this is easy to read: consecutive frames differ in 1 cell
of 100, two random frames in 49, and the closest "revisit" still in 22.

*The explanation.* The rule is simple and the same in every run: groups
glide across the grid. But a frame records _where each group is_. With
several groups, each at its own place on the torus, describing a frame
takes about 2 numbers per group plus their sizes. A frame repeats only if
all groups are back in the same places at once, like a lock with many
dials, which practically never happens.

The neuroscience data differ here: a monkey makes the same reach hundreds
of times, so the brain passes through the same states again and again and
the manifold is densely sampled. The boids have no such repeated "trials".

== 100 runs: the numbers settle <sec-100>

With 100 runs (`data/seeds100`) the frames still do not get close (the
nearest frame outside a 50-step window moves only from 71.6 with 1 run to
57.2 with 100; two random frames are 97.3 apart), but the estimates stop
changing. Neighbour-based methods use one frame out of $e = 20$.

#figure(
  table(
    columns: 6,
    align: (left, center, center, center, center, center),
    stroke: none,
    table.hline(),
    [runs pooled], [PCA frames], [PCs for 90%], [PR], [TwoNN], [MLE],
    table.hline(stroke: 0.5pt),
    [1], [2000], [36], [24.6], [15.6], [13.8],
    [4], [8000], [46], [30.1], [23.9], [14.8],
    [16], [32 000], [51], [35.9], [26.8], [25.5],
    [50], [100 000], [51], [34.9], [24.6], [23.8],
    [100], [200 000], [51], [35.2], [24.9], [24.2],
    table.hline(),
  ),
  caption: [PCA (all frames) and intrinsic dimension ($e = 20$, Theiler window $w = 50$) of the first $n$ default runs pooled. Both level off from 16 runs on.],
) <tab-100>

- _Linear dimension:_ 51 PCs for 90% of the variance, from 16 runs on.
  One run alone needs 30 to 38 (median 35).
- _Intrinsic dimension:_ about 25, with TwoNN and MLE in agreement and no
  dependence on the Theiler window (24.9 and 24.2 for every $w$ from 20 to
  400). The frames are still far apart, so this is the dimension at that
  scale, and best read as a lower bound.
- _Runs are interchangeable:_ the top 10 PCs of two different runs overlap
  as much as those of the two halves of one run (overlap 0.18 to 0.55
  between runs, 0.21 to 0.49 within; 1 = same directions, 0.1 = random).
  The overlap is the mean $cos^2$ of the principal angles between the two
  10-dimensional spaces the PCs span.
- _Isomap and UMAP_ give a round cloud with all runs mixed. The only
  structure is a patch of early frames: all runs start from boids spread
  at random, so their first frames look alike. Isomap's residual variance
  bends softly at 4 coordinates (0.34) and is still 0.25 at 10.

#figure(
  image("/data/seeds100/embedding_umap_k10_count_w1_b0_e20_none.png", width: 80%),
  caption: [UMAP of 10 000 frames from 100 default runs, coloured by time (top) and run (bottom).],
) <fig-100-umap>

_A wrong prediction._ From the 4-run data I predicted that more runs could
not help the neighbour-based methods, because frames would never get
close. They did not get much closer, but the estimates settled anyway: the
estimators need enough points for the distance ratios to settle, not close
repeats.

#takeaway[Frames of the default flock lie on a curved surface of about 25
dimensions inside the 100-sensor space; a flat description needs about 51.
That is far too many dimensions to draw, so the pictures show a cloud.]

= Several settings: sweeps of the rule weights <sec-sweeps>

== Alignment from 0 to 2 <sec-sweep1>

`src/sweep.py`, `data/sweep_alignment`: alignment 0, 0.5, 1, 1.5, 2, the
other weights at their defaults, 20 runs each.

#figure(
  table(
    columns: 5,
    align: (center, center, center, center, center),
    stroke: none,
    table.hline(),
    [alignment], [PCs for 90%], [PR], [TwoNN], [MLE],
    table.hline(stroke: 0.5pt),
    [0], [25], [19.5], [11.8], [5.5],
    [0.5], [34], [25.1], [19.8], [13.5],
    [1], [51], [35.8], [26.1], [25.5],
    [1.5], [40], [23.2], [15.5], [14.4],
    [2], [42], [26.3], [12.1], [12.3],
    table.hline(),
  ),
  caption: [Dimensions per alignment value (20 runs pooled; ID with $e = 20$, $w = 50$).],
) <tab-sweep1>

The dimension peaks at the default (alignment 1) and falls on both sides.
In the frame pictures only alignment 0 separates: its frames form thin
strands, each a stretch of consecutive frames of one run (the time problem
again, which also shows as TwoNN and MLE disagreeing at this value). The
other values share one blob.

#figure(
  image("/data/sweep_alignment/embedding_umap_k10_count_e20.png", width: 80%),
  caption: [UMAP of the alignment sweep, coloured by alignment (top) and time (bottom). Made before the random draw order: alignment 2 (yellow) is drawn last and covers the other values in the blob.],
) <fig-sweep1-umap>

== All three weights, 5 $times$ 5 $times$ 5 <sec-sweep3>

`src/sweep3.py`, `data/sweep3`: separation, alignment and cohesion each 0,
0.5, 1, 1.5, 2: 125 combinations, 20 runs each. Per combination, PCA uses
all frames and the ID uses $e = 20$ and $w = 50$ (values in
`data/sweep3/metrics_table.txt`).

#figure(
  image("/data/sweep3/dimension_grid_k10_count.png", width: 100%),
  caption: [PCs for 90% (top), TwoNN (middle) and MLE (bottom) for every combination. One panel per separation value; inside, alignment left to right and cohesion bottom to top.],
) <fig-sweep3-grid>

- _No alignment and no cohesion_ (bottom-left corner of each panel): the
  boids do not group, and the dimensions are highest: 79 to 86 PCs for
  90%, TwoNN 41 to 49 (19 and 27 at separation 0.5 and 1).
- _Low separation (0, 0.5), cohesion 1 or more, some alignment:_ PCA needs
  81 to 85 PCs, but TwoNN gives only 5 to 13 and MLE 2 to 7: few
  dimensions, strongly curved. Not yet trusted: the two estimators
  disagree, and slow dynamics push both down.
- _High separation (1.5, 2), medium cohesion and alignment:_ TwoNN 20 to
  31; the default (1.5, 1, 1) gives 26, as with 100 runs.
- Over the whole grid: 20 to 86 PCs for 90%, TwoNN 3.2 to 48.6.

*Frame pictures.* UMAP (20 000 frames, 8 per run) and Isomap (10 000) give
one cloud. Alignment 0 occupies its own region and low cohesion sits in the
middle; separation shows no pattern. UMAP's small clusters around the cloud
are all frame 0: the first frame depends only on the seed, so a seed's
first frames from all 125 combinations land together. Isomap's residual
variance bends softly at 4 coordinates (0.26) and is 0.15 at 10.

#figure(
  image("/data/sweep3/embedding_umap_k10_count.png", width: 100%),
  caption: [UMAP of 20 000 frames from all 2500 runs, 2D (top) and 3D (bottom), coloured by separation, alignment, cohesion and frame.],
) <fig-sweep3-umap>

#takeaway[The rules set how big the cloud of frames is (from about 3 to
about 49 intrinsic dimensions), but frames of different rules still mix in
the pictures: a frame mostly records where the groups happen to be, which
differs between any two runs, whatever their rules.]

= Whole runs: the manifold of behaviours <sec-runs>

== The idea <sec-runs-idea>

"Similar behaviour" is a property of a whole run (how clumped the boids
are, how fast the picture changes), not of where the groups are at one
moment. Comparing the frames of two runs, even step by step, fails for the
reason of @sec-why. So each run is first summarized by numbers that do not
depend on where the groups are, and then each run is one point:

#align(center)[
  frames: one run = 2000 points, never repeating $quad -->$ runs cannot be matched \
  runs: one run = 1 point, its behaviour summary $quad -->$ runs can be compared
]

Every run is generated by three numbers (the rule weights) plus its seed,
so the summaries of all runs should lie on a surface of at most 3
dimensions.

== The fingerprint <sec-fingerprint>

`src/run_fingerprints.py`. From the readings of frames 500 to 1999 (after
the start-up phase), 104 numbers per run:
- _clumping profile_ (100 numbers): in every frame, the readings sorted
  from the fullest to the emptiest cell, averaged over frames;
- _change_ (3 numbers): the average distance between frames 1, 5 and 25
  steps apart;
- the run's own PCA _participation ratio_ (1 number).
Each number is z-scored across the 2500 runs (minus its mean, divided by
its standard deviation), and each part is divided by the square root of
its length, so that the 100-number profile does not outweigh the others.
The fingerprint uses the readings only, so it works for any system.

#figure(
  image("/data/sweep3/fingerprint_profiles_b500.png", width: 70%),
  caption: [Clumping profile of five combinations (separation, alignment, cohesion), averaged over the 20 runs. (0, 0, 0): the boids are spread over almost all cells (fullest cell about 10 boids); (0, 1, 1): almost all boids in a few cells (fullest cell about 273).],
) <fig-profiles>

== Results <sec-runs-results>

*Same rules, same behaviour.* Fingerprints of two runs with the same
combination are a median 0.32 apart, of different combinations 2.01. For
each run, the most similar other run has the same combination in 927 of
2500 cases (37%), is one grid step away (one weight differs by 0.5) in 430
and two steps in 429: 72% are within two steps. The remaining 28% are
farther: some distant combinations give nearly the same behaviour.
(A first test on 5 well-separated combinations, one-off command, with the
clumping profile alone: 99 of 100 nearest runs had the same combination.)

*About 2 dimensions.* With one point per combination (the average of its
20 runs, 125 points):
- PCA: 2 PCs for 90% (72.5% and 17.6% of the variance), PR 1.8; with all
  2500 runs 3 PCs, PR 1.9;
- ID: TwoNN 2.3, MLE 1.8;
- Isomap residual variance: 0.149 with 1 coordinate, 0.008 with 2, then
  flat: a sharp bend at 2, the clearest dimension signal of the project.

#figure(
  image("/data/sweep3/fingerprint_dimension_b500.png", width: 100%),
  caption: [Left: cumulative variance of PCA of the fingerprints (first 20 PCs). Right: Isomap residual variance of the 125 combination averages.],
) <fig-fp-dim>

#figure(
  image("/data/sweep3/fingerprint_isomap_means_b500.png", width: 100%),
  caption: [Isomap of the 125 combination averages, 2D (top) and 3D (bottom), coloured by separation, alignment and cohesion.],
) <fig-fp-isomap>

*Which weights matter.* In Isomap the 125 combinations lie along one bent
curve, with a few points apart. Along the curve cohesion and alignment
change in order: cohesion 0 with rising alignment on one arm, alignment 0
in a cluster below, high cohesion along the other arm; the points apart at
the top have alignment and cohesion both 0. Separation is mixed all along
the curve. UMAP of the 2500 runs splits into islands by cohesion and
alignment, with separation mixed inside them.

#figure(
  image("/data/sweep3/fingerprint_umap_runs_b500.png", width: 100%),
  caption: [UMAP of the 2500 runs, coloured by separation, alignment and cohesion.],
) <fig-fp-umap>

#takeaway[At the level of whole runs the methods find what the frames hid:
runs with the same rules cluster, similar rules lie next to each other,
and the behaviours span about 2 dimensions. Alignment and cohesion set
where a run lies; separation hardly moves it, as this fingerprint sees it.
This is the neural-manifold picture at the level of behaviours: a few
hidden variables that organize what the sensors record.]

= Dimensions: what each number means <sec-dims>

- _Upper bound._ A run's state is 1600 numbers; the sensors show 100 that
  always add up to 400, so at most 99 dimensions are visible.
- _Linear dimension_ (PCA): how many flat directions contain the points.
- _Intrinsic dimension_ (TwoNN, MLE, Isomap's bend): how many directions
  the surface has locally, however curved.
- _Latent dimension:_ how many hidden variables a model needs to reproduce
  the data (for example the bottleneck size of an autoencoder, or the
  factors of LFADS or CEBRA). Not measured yet.

For frames of the default rules: linear 51, intrinsic about 25. For
behaviours across all rules: linear 2, intrinsic about 2.

= Open points and next steps <sec-next>

+ *Robustness of the 2 dimensions.* Recompute the fingerprints another way
  (presence readings, a coarser or finer sensor grid, each part alone). If
  the answer stays about 2, it is a property of the boids, not of the
  fingerprint.
+ *Latent dynamics* (`.docs/plan.md`): model how the state moves in time
  (jPCA, GPFA, LFADS, CEBRA), the methods of the monkey studies.
+ *Comparing runs with CCA* (Gallego et al. 2020). CCA lines up two data
  sets row by row, so row $t$ of one run must correspond to row $t$ of the
  other. The monkey data have that (same reach, same time since movement
  start); two boid runs do not. Pairing by time works at best for the
  start-up phase.
+ *Low ID with strong grouping.* The low values at low separation and high
  cohesion (@sec-sweep3) need a check against the time problem.
+ *Which monkey paper is the main reference* (Churchland 2012, Gallego
  2017/2018 or Gallego 2020): it decides which latent-dynamics method comes
  first.

= Reproducing <sec-repro>

Run from `src/` with the project environment (`uv run`). Each script's
settings are constants at the top of its `if __name__ == "__main__":` block.

#figure(
  table(
    columns: 2,
    align: (left, left),
    stroke: none,
    table.hline(),
    [script], [what it does],
    table.hline(stroke: 0.5pt),
    [`boids.py`], [simulates runs (currently 100 seeds into `data/seeds100`)],
    [`sensors.py`, `plots.py`], [readings and raster figures],
    [`pca.py`], [PCA, per run and pooled, overlaps (@sec-100)],
    [`intrinsic_dim.py`], [TwoNN and MLE: subsampling, Theiler windows, runs pooled],
    [`embedding.py`], [Isomap and UMAP of frames],
    [`sweep.py`], [alignment sweep: simulation and all methods],
    [`sweep3.py`], [5 $times$ 5 $times$ 5 sweep: simulation and all methods],
    [`run_fingerprints.py`], [fingerprints of whole runs and their manifold],
    [`checks/pca_sklearn.py`], [PCA against a PCA by hand],
    [`checks/id_skdim.py`], [TwoNN and MLE against scikit-dimension],
    table.hline(),
  ),
  caption: [Scripts. The scripts for one setting (`pca.py`, `intrinsic_dim.py`, `embedding.py`) now read `data/seeds100`; the 4-run results of @sec-4seeds came from the same scripts with `RUN_DIR` set to `data/example` and the settings named there.],
) <tab-scripts>
