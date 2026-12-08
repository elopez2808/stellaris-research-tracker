# Tech tree view: design

Date: 2026-12-08
Status: approved 2026-12-08

## Why

Players use the tracker to plan research paths: "I want Titans, then
Gigastructures. What do I need, in what order, and how likely am I to be offered
each step?" The card view answers "what can I draw next?" well, but it doesn't
answer "how do I get from here to there?". The existing **Path to** panel
answers that for one tech at a time, as a list.

A traditional tech tree (like the androdawton Stellaris tech tree) shows those
chains as a picture. This design adds one to the tracker without losing what
makes the tracker different: live odds for your empire, and imported mods.

## Goals

- A tree view that shows prerequisite chains as cards connected by lines,
  reading left to right in steps.
- Players can pin several goals per campaign, see the combined route, and see on
  the normal cards which techs are on their plan.
- Works for vanilla, ACOT, Gigastructures **and imported mods**, with no
  per-mod preparation.
- Reuses the tracker's icons, odds, researched state, and availability rules, so
  the tree and the cards never disagree.

## Non-goals

- Not a copy of the reference site's look or layout. It follows the tracker's
  own design.
- No editing of tech data, and no "optimal path" solver beyond what
  `stepsTo()` already does (pick the cheapest option in either/or groups).
- No server, accounts, or sharing beyond the existing backup code and file save.

## Anti-goals (would make it a failure even if it works)

- The tree disagrees with the cards about what's researched, available, or
  likely.
- An imported mod's techs are missing from the tree, or its links are wrong.
- The page gets noticeably heavier or slower for people who never open the tree.
- Losing anyone's saved progress, or breaking older backup codes or saved files.

## Constraints (from the current code)

- The site is a single `index.html` with vanilla JS and inline CSS, hosted on
  GitHub Pages, with no build step. The new code stays in that file, with no
  libraries.
- Every tech lives in the in-memory array `T`. Prerequisites are already resolved
  for every source:
  - `x.p`: all-of prerequisites (indices into `T`)
  - `x.pa`: either/or groups (arrays of indices)
  - `x.any`: an extra "any one of" group
  - Imported mods rewrite these when they load (`umApply...`, around line 3760),
    and the mod switches (`applyModAlt`, `refreshVis`) swap them per campaign.
  - So the tree must be **built from `T` each time it's shown**, never from
    precomputed data.
- `vis(x)` says whether a tech belongs to the current campaign's mod set.
  `available(x, E)` says whether the empire can get it. `done` is the
  researched set. `computeOdds` / `allOdds()` give the draw odds.
  `stepsTo(target)` returns the unresearched chain and the choice made in each
  either/or group.
- Campaign data lives in `S.camps[name]` and is saved by `commit()`. Backup codes
  and campaign files serialize the whole campaign object, so a new field on it
  travels with them automatically.
- Icons are now files (`icons/f/N.webp`), loaded lazily through `iconHTML(x)`.

## Approaches considered

1. **Draw it ourselves, in columns (chosen; columns are steps, see Layout).** HTML cards for techs,
   one SVG layer underneath for the lines. No dependencies, matches the site, and
   the goal views are small. The cost is writing the layout and the pan/zoom, and
   stage 3 (the full map) needs care with size.
2. **A graph library (for example Cytoscape with an automatic layout).** Pan,
   zoom and layout come built in, but it adds roughly 400–600 KB, looks generic
   unless heavily restyled, and ignores tiers unless forced. Rejected: it works
   against the recent size work and the site's look.
3. **A strict tree like the reference.** Each tech gets only one parent, so a
   tech with several prerequisites gets duplicated or loses links. Rejected:
   misleading for planning.

The player picked approach 1, built in three stages.

## Design

### Layout (shared by all stages)

- **Columns are steps, not tiers** (decided by the player). A tech's column is
  the length of its longest prerequisite chain within the techs being shown:
  techs with no shown prerequisite are column 0, and every other tech is one
  more than its furthest shown prerequisite. So every line runs left to right.
  - Why not tiers: in the current data, 1,123 of the 2,263 prerequisite links
    join two techs in the same tier (177 of 569 in vanilla), and 38 point from
    a higher tier to a lower one. Tier columns would need sub-columns and
    backwards lines.
  - The tier still shows on every card as a small badge, and the status line
    says "Waiting for Tier N" when that's what blocks it.
  - Count all shown links, including either/or ones, when working out columns.
    Guard against cycles (bad mod data) by capping the depth and ignoring a
    link that would close a loop.
- **Rows** are ordered to keep lines from crossing. Use the usual layered-graph
  approach: an initial order by area and then category, followed by a few
  barycenter passes (sort each column by the average row of its linked techs,
  alternating left-to-right and right-to-left). Four passes are enough at this
  size.
- **Lines** are drawn in one `<svg>` behind the cards, as cubic curves from the
  right edge of the prerequisite to the left edge of the tech.
  - Solid line: all-of prerequisite (`x.p`).
  - Dashed line: either/or (`x.pa`, `x.any`). The option `stepsTo` picked is drawn
    normally; the others are faint.
- **Tech card (compact):** icon, name, area colour stripe, and one status line.
  The status line reuses `stepState()`: researched, the odds percentage in your
  next pick, waiting for a tier, not available (with the reason in a tooltip), or
  event-only.
  - Researched techs are dimmed with a tick.
  - Goal techs get a star.
  - Hidden-by-mod techs (`!vis(x)`) are never drawn.
- **Interaction:**
  - Tap a card to select it, which highlights its chain.
  - The tick button marks a tech researched, through the same function the cards
    use, so `commit()` and the odds update.
  - "Open card" jumps to the tech in the card view, as the "In the draw" list
    does today.
  - Drag to pan. Pinch or Ctrl+wheel to zoom (CSS `transform` on one wrapper),
    with zoom buttons too.
  - The keyboard can move between cards in reading order.
- **Phones:** the same columns, panned sideways. Default zoom fits about two
  columns. No separate layout.

### Stage 1: goal tree

- An entry point on every place that opens **Path to** today: a "Show as tree"
  button in the Path to panel. Keep the existing list panel; the tree is a second
  way to view the same chain.
- The tree shows the target plus `stepsTo(target).list`. Researched
  prerequisites are included one level back, dimmed, so the player sees what
  they're building on. For either/or groups, all options are shown, and the
  picked one is drawn as the main line.
- It opens in a full-screen layer, like the Path to panel, with a close button
  and the Esc key. The URL hash `#tree=<techkey>` lets the back button close it.

### Stage 2: pinned goals (the plan)

- A campaign field, `S.camps[cur].plan = [techKey, ...]`, in order. Stored as
  keys rather than indices, so it survives data updates and mod re-imports.
  Unknown keys are kept, not dropped, the same way `XKEYS` keeps unknown
  researched keys.
- "Add to plan" / "Remove from plan" appear in the Path to panel (opened today
  by long-press, right-click or Shift+Enter on a card) and on tree cards. Cards
  in the card view get a small plan toggle beside the existing tick. (My call:
  long-press alone is too hidden for a core feature.)
- **Plan view:** the tree of the union of `stepsTo(goal)` for every goal, with
  shared prerequisites drawn once. Goals are starred and numbered by plan order.
  Goals are reordered by drag or by up/down buttons in a short list above the
  tree.
- **On the normal cards:** a small "On plan" tag (or "Plan goal") on any tech in
  that union. Optional filter: "On plan only", added beside the existing
  filters.
- Researching a goal leaves it in the plan, ticked, until the player removes it
  ("clear finished").
- Backup codes and campaign files include `plan` automatically. An older version
  of the site loading a newer file ignores the field.

### Stage 3: full map (browse forward)

- A "Tree" switch beside the card view, per area (Physics, Society,
  Engineering), showing every visible tech in that area with its links.
  Prerequisites from another area show as small stubs at the column edge,
  labelled with the tech name, and tapping one jumps there.
- Selecting a tech highlights everything it leads to (forward) as well as its
  chain (back).
- **Size:** about 540 techs at most per area with ACOT and Giga.
  - Lay out once per change of mods or campaign, and cache the result.
  - Render cards only inside the visible area plus a margin (an
    `IntersectionObserver` or a simple viewport check on pan).
  - Draw lines with one `<path>` per tech.
- Search and the existing filters apply; techs that are filtered out fade rather
  than disappear, so the layout doesn't jump.

## Mod support (how it stays automatic)

- The tree reads `T`, `vis()`, `done`, `available()` and the odds at render time.
  Imported mods already write their techs and prerequisites into `T`, so they
  appear with no extra work.
- When a mod's prerequisite names a tech that isn't loaded, it's already reported
  as missing during import (`miss`) and has no index, so no line is drawn. Show a
  small "needs a tech from a mod that isn't loaded" note on that card instead.
- Mod techs without their own icon fall back to the category icon, as they do
  now.

## Testing

- Unit-style checks in the browser console or a small test page:
  - Layout gives every visible tech a column equal to its tier.
  - Every `x.p` and `x.pa` link that has both ends visible is drawn.
  - The plan union matches the `stepsTo()` results.
  - Plan keys survive a round trip through the backup code and a campaign file.
- Manual checks: vanilla only, ACOT and Giga, an imported mod with a
  cross-mod prerequisite, phone width, keyboard only, dark and light themes.
- Performance: opening the full Physics map with ACOT and Giga should take well
  under a second on a mid-range phone, and panning should stay smooth.

## Left to the builder

- The exact visual style of tree cards and lines, within the site's existing
  tokens and dark/light themes.
- Whether to add zoom-to-fit and minimap controls in stage 3.
- The exact wording of buttons and tags. Follow the existing voice: short and
  plain.
- Release notes: add a version entry in the in-page version history for each
  stage.

## Calls made without asking (check these)

- The Path to panel stays, and the tree is a second view of the same chain
  rather than a replacement.
- The plan is per campaign, not global.
- Finished goals stay in the plan until cleared.
- The full map (stage 3) is per area, not all three areas at once.
