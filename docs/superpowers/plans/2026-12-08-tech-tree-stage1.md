# Tech Tree Stage 1 (Goal Tree) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add a "Show as tree" button to the Path to panel. It opens a
full-screen, pannable tree of the chain to that tech: steps as columns, lines
for prerequisites, and live status on each card.

**Architecture:** All new code goes inside the main `<script>` and the second
`<style>` block of `index.html`, next to the Path to code (around line 3367).
- Two pure functions build and place the graph: `treeGraph` and `treeLayout`.
- A render function draws HTML cards over one SVG layer inside a new overlay,
  `#treeov`, using the same overlay pattern as `#pathov`.
- Tests live in a test page that loads `index.html` in an iframe and calls its
  globals.

**Tech Stack:** Vanilla JS, CSS and inline SVG, in a single HTML file. No
libraries. Testing runs in the browser (Node isn't installed on this machine).

**Spec:** `docs/superpowers/specs/2026-12-08-tech-tree-design.md` (sections
"Layout" and "Stage 1")

## Global Constraints

- No new libraries and no build step. Everything ships inside `index.html`,
  except the test page.
- Build from live data every time the tree opens: `T`, `vis(x)`, `done`,
  `available(x,E)`, `allOdds()`, `stepState(i,O,E)` and `stepsTo(i)`. Never
  precompute.
- Columns are steps: column = 1 + the furthest shown prerequisite's column,
  and roots are column 0. Tier shows as a badge (`P3`, `S2`, `E5`, using
  `AREAS[a][0]+t`, the same as Path to's `tag()`).
- Line styles:
  - Solid: all-of (`x.p`).
  - Dashed: either/or (`x.pa`, `x.any`). The option `stepsTo` picked is drawn
    at full strength; the others are faint.
- Never draw a tech where `!vis(x)`. Never draw a line with a missing end.
- Use the site's CSS tokens (`--fg`, `--muted`, `--line`, `--phy`, `--soc`,
  `--eng`, `--panel`, `--raise-a`) so dark and light themes both work.
- Copy, exactly:
  - Button: `Show as tree`
  - Overlay title: `Tree to <tech name>`
  - Close button `aria-label`: `Close tree`
- Card size 208×68 px, column gap 64 px, row gap 14 px. Zoom limits 0.35 to
  1.5. On narrow screens (under 700 px), the starting zoom fits two columns.

## Review Focus

- **Target already researched:** the tree shows the target plus its direct
  prerequisites, all dimmed. No empty canvas, no error. (Test in Task 1.)
- **Bad mod data with a prerequisite loop:** layout finishes and gives every
  node a column. (Test in Task 1.)
- **An either/or option hidden by a mod switch:** it's left out, and no line
  points at nothing. (Test in Task 1.)
- **Ticking a tech inside the tree:** the tree redraws, and the cards behind it
  update through `toggle()`. (Manual check in Task 2.)
- **Phone width:** the tree pans sideways with one finger, and the page behind
  doesn't scroll. (Manual check in Task 3.)

---

### Task 1: Graph and layout (pure functions + test page)

**Files:**
- Modify: `index.html`. Add both functions right after `stepState` (around
  line 3397).
- Create: `tests/tree.html`

**Interfaces:**
- Produces:
  - `treeGraph(target:number) -> {ids:number[], edges:{from:number,to:number,or:boolean,picked:boolean}[]}`
    - `ids`: the target, every index in `stepsTo(target).list`, every option of
      each either/or group in that chain, and the researched direct
      prerequisites of each included unresearched tech (one level back).
      Keep only techs where `vis(T[i])` is true. No duplicates.
    - `edges`: one per prerequisite link where both ends are in `ids`.
      - `or` is true for `x.pa` and `x.any` links.
      - `picked` is true for all-of links, and for the either/or option whose
        index equals the group's `pick` from `stepsTo`.
      - If the target is researched, `ids` is the target plus its visible
        direct prerequisites.
  - `treeLayout(ids:number[], edges) -> {col:Map<number,number>, row:Map<number,number>, cols:number, rows:number}`
    - Column rule: see Global Constraints. Ignore any edge that would close a
      loop. Cap the depth at `ids.length`.
    - Rows: start in order of area (p, s, e), then category, then name. Then
      run 4 barycenter passes, alternating forward and backward: sort each
      column by the mean row of its neighbours in the previous column (or the
      next column, on backward passes), and keep the current order on ties.
      Rows are re-packed 0..n-1 in each column. `rows` is the largest column
      size.
- `tests/tree.html` exposes `check(name, fn)`.
  - It loads `../index.html` in a hidden iframe (`id="app"`), then runs each
    check with `W = iframe.contentWindow` and evaluates globals as
    `W.eval('treeGraph(…)')`.
  - Each check prints `PASS name` or `FAIL name: message` into a `<pre id="out">`.
  - The last line is `DONE n passed, m failed`.

- [ ] **Step 1: Write the failing checks in `tests/tree.html`**

  Reset state before each check: `W.eval('done.clear()')`. Look up techs by key
  with `W.eval('KEYIDX["tech_lasers_3"]')`.

  ```js
  check('graph includes target and its chain', () => {
    const t = W.eval('KEYIDX["tech_lasers_3"]');
    const g = W.eval(`treeGraph(${t})`);
    const chain = W.eval(`stepsTo(${t}).list`);
    assert(g.ids.includes(t)); for (const j of chain) assert(g.ids.includes(j));
    assert(new Set(g.ids).size === g.ids.length, 'no duplicates');
  });
  check('every edge has both ends in ids', () => {
    for (const k of ['tech_lasers_3','tech_titans','tech_battleships']) {
      const g = W.eval(`treeGraph(KEYIDX["${k}"])`);
      for (const e of g.edges) assert(g.ids.includes(e.from) && g.ids.includes(e.to));
    }
  });
  check('columns follow steps', () => {
    const t = W.eval('KEYIDX["tech_titans"]');
    const g = W.eval(`treeGraph(${t})`), L = W.eval(`treeLayout(${JSON.stringify(g.ids)}, ${JSON.stringify(g.edges)})`);
    for (const e of g.edges) assert(L.col.get(e.to) > L.col.get(e.from), 'line runs left to right');
    assert(L.col.get(t) === L.cols - 1, 'target in last column');
  });
  check('researched target shows itself plus direct prerequisites', () => {
    const t = W.eval('KEYIDX["tech_lasers_3"]'); W.eval(`done.add(${t})`);
    const g = W.eval(`treeGraph(${t})`), x = W.eval(`T[${t}]`);
    assert(g.ids.length === 1 + x.p.filter(p => W.eval(`vis(T[${p}])`)).length);
  });
  check('layout survives a prerequisite loop', () => {
    const L = W.eval('treeLayout([1,2,3],[{from:1,to:2},{from:2,to:3},{from:3,to:1}])');
    assert([1,2,3].every(i => Number.isInteger(L.col.get(i))));
  });
  check('hidden either/or option is left out', () => {
    // pick any tech with an x.pa group that has a mod tech in it; turn that mod off
    const r = W.eval(`(()=>{for(const x of T){for(const g of (x.pa||[])){const m=g.find(j=>T[j].mod);if(m!=null)return [x.i,m,T[m].mod]}}return null})()`);
    assert(r, 'fixture tech exists');
    W.eval(`emp().mods[${JSON.stringify(r[2])}]=false; refreshVis()`);
    const g = W.eval(`treeGraph(${r[0]})`);
    assert(!g.ids.includes(r[1]));
    W.eval(`emp().mods[${JSON.stringify(r[2])}]=true; refreshVis()`);
  });
  ```

  Note: `L.col` is a Map, so it doesn't survive `W.eval`'s return as JSON-like
  data. Evaluate inside the iframe and return plain objects. For example, wrap
  calls as `W.eval('(()=>{const L=treeLayout(...);return {col:Object.fromEntries(L.col),cols:L.cols}})()')`
  and adjust the assertions to use `L.col[i]`. Decide this once and use it in
  every check.

- [ ] **Step 2: Run the checks and confirm they fail**

  Run: start the `stellaris-site` preview and open
  `http://localhost:8791/tests/tree.html`.
  Expected: `FAIL … treeGraph is not defined`, and the last line is
  `DONE 0 passed, 6 failed`.

- [ ] **Step 3: Implement `treeGraph(target)` and `treeLayout(ids, edges)` in `index.html`**

  Reuse `stepsTo(target)` for `list` and `groups` (`{for, opts, pick}`).
  Barycenter as described in Interfaces.

- [ ] **Step 4: Run the checks and confirm they pass**

  Expected: `DONE 6 passed, 0 failed`. The main page console shows no errors.

- [ ] **Step 5: Commit**

  ```bash
  git add index.html tests/tree.html
  git commit -m "Add goal tree graph and layout"
  ```

### Task 2: Tree overlay (render, tick, open card)

**Files:**
- Modify: `index.html`
  - CSS: add `.trov` and `.tr*` rules after the `.pmbox` rules (around line 297).
  - JS: add `openTree`, `closeTree` and `showCard` after `treeLayout`.
  - Refactor the `[data-jump]` handler (around line 3975) to call `showCard(i)`.
- Modify: `tests/tree.html`

**Interfaces:**
- Consumes: `treeGraph`, `treeLayout` (Task 1)
- Produces:
  - `TREE_OPEN: number|null`
  - `openTree(i:number) -> void`
  - `closeTree() -> void`
  - `showCard(i:number) -> void`: the body of today's `[data-jump]` handler,
    moved into a function. That handler now calls it.
- DOM: `#treeov.trov`, holding:
  - `.trbox` (`role="dialog" aria-modal="true"`), with a header containing
    `h2` (`Tree to <name>`), a zoom group and `.trx` (`aria-label="Close tree"`)
  - `.trstage` (the pan/zoom viewport)
  - `.trworld` (the transformed layer), holding one `<svg class="trlines">` and
    one `.trcard[data-i]` per node, positioned absolutely from `col`/`row` with
    the sizes in Global Constraints

- [ ] **Step 1: Add checks to `tests/tree.html`**

  ```js
  check('openTree draws one card per node and one path per edge', () => {
    const t = W.eval('KEYIDX["tech_titans"]'); W.eval(`openTree(${t})`);
    const d = W.document, g = W.eval(`treeGraph(${t})`);
    assert(d.querySelectorAll('#treeov .trcard').length === g.ids.length);
    assert(d.querySelectorAll('#treeov .trlines path').length === g.edges.length);
    assert(d.querySelector('#treeov h2').textContent === 'Tree to ' + W.eval(`T[${t}].n`));
    W.eval('closeTree()'); assert(W.document.getElementById('treeov').hidden);
  });
  check('ticking in the tree marks researched and redraws', () => {
    const t = W.eval('KEYIDX["tech_titans"]'); W.eval(`openTree(${t})`);
    const b = W.document.querySelector('#treeov .trcard:not(.done) [data-mark]');
    const j = +b.dataset.mark; b.click();
    assert(W.eval(`done.has(${j})`));
    assert(W.document.querySelector(`#treeov .trcard[data-i="${j}"]`).classList.contains('done'));
    W.eval('closeTree()');
  });
  check('card notes a prerequisite from a mod that is not loaded', () => {
    const t = W.eval('KEYIDX["tech_titans"]'); W.eval(`T[${t}].pmiss=['tech_not_loaded']; openTree(${t})`);
    assert(W.document.querySelector(`#treeov .trcard[data-i="${t}"]`).textContent.includes("Needs a tech from a mod that isn't loaded"));
    W.eval(`delete T[${t}].pmiss; closeTree()`);
  });
  ```

- [ ] **Step 2: Run the checks and confirm the new ones fail**

  Expected: `DONE 6 passed, 3 failed`.

- [ ] **Step 3: Implement the overlay in `index.html`**

  **Each card** contains:
  - `iconHTML(x)` and the name
  - the tier badge
  - one status line from `stepState(i,O,E).txt`, shortened to the percentage
    when `k==='pool'`
  - a tick button `[data-mark=i]` with `aria-label="Mark <name> researched"`
  - an "Open card" button `[data-card=i]`

  **Classes:**
  - Card: `done`, `tgt` (the target, which gets a ★ before its name), and
    `pm-<k>` from `stepState`.
  - Line: `path.or` for dashed, `path.alt` for faint (`or && !picked`), and
    `path.done` when the `from` tech is researched.
  - Lines are cubic curves from the right middle of `from` to the left middle
    of `to`.

  **Clicks:**
  - Tick button: `toggle(j)`, then `openTree(TREE_OPEN)`.
  - "Open card": `closeTree(); closePath(); showCard(j)`.
  - Tapping a card body selects it (`.sel`) and adds `.hl` to its upstream
    cards and lines inside the shown graph.
  - `Esc` closes the tree only (the Path to panel stays open under it).

  **Missing mod prerequisites:**
  - In the mod-import code (around line 3762, where `miss.push(k)` runs),
    also store the unresolved keys on the tech as `x.pmiss` (an array of
    keys). Clear `x.pmiss` whenever that code reassigns `x.p`.
  - A tree card whose `x.pmiss` isn't empty shows an extra line:
    `Needs a tech from a mod that isn't loaded`.

  **Other behaviour:**
  - Set `location.hash = 'tree=' + T[i].k` on open. `hashchange` away from
    `#tree=` closes the tree, and `closeTree` clears the hash with
    `history.back()` if it was the one that set it.
  - Lock page scroll the same way as Path to (`pmlock`).
  - Focus `.trx` on open, and return focus to the "Show as tree" button on close.

- [ ] **Step 4: Run the checks and confirm all pass**

  Expected: `DONE 9 passed, 0 failed`.

  Manual check in the preview:
  - Open Titans' Path to, then `W.openTree`. Ticking a card updates the card
    view behind it after closing.
  - Both themes look right.

- [ ] **Step 5: Commit**

  ```bash
  git add index.html tests/tree.html
  git commit -m "Add goal tree overlay"
  ```

### Task 3: Pan, zoom and keyboard

**Files:**
- Modify: `index.html` (JS in `openTree`'s one-time setup, plus CSS)
- Modify: `tests/tree.html`

**Interfaces:**
- Consumes: the `#treeov` DOM from Task 2
- Produces: `TREE_VIEW = {x:number, y:number, z:number}`, applied as
  `transform: translate(x px, y px) scale(z)` on `.trworld`, and kept for the
  life of the page.

- [ ] **Step 1: Add a check**

  ```js
  check('zoom buttons clamp between 0.35 and 1.5', () => {
    W.eval('openTree(KEYIDX["tech_titans"])');
    const zin = W.document.querySelector('#treeov [data-zoom="in"]'), zout = W.document.querySelector('#treeov [data-zoom="out"]');
    for (let k = 0; k < 20; k++) zin.click(); assert(W.eval('TREE_VIEW.z') === 1.5);
    for (let k = 0; k < 40; k++) zout.click(); assert(W.eval('TREE_VIEW.z') === 0.35);
    W.eval('closeTree()');
  });
  ```

- [ ] **Step 2: Run it and confirm it fails**

  Expected: `DONE 9 passed, 1 failed`.

- [ ] **Step 3: Implement pan and zoom**

  - **Drag:** Pointer Events on `.trstage`, with `touch-action:none` on the
    stage only.
  - **Pinch:** two-pointer distance ratio, anchored at the midpoint.
  - **Wheel:** Ctrl/⌘+wheel zooms at the cursor; a plain wheel pans.
  - **Zoom buttons:** `[data-zoom="in"|"out"|"fit"]`. In and out step ×1.25
    around the stage centre and clamp to 0.35–1.5. Fit scales the whole graph
    into the stage within the limits.
  - **On open:** if the stage is under 700 px wide, fit two columns; otherwise
    fit the whole graph. In both cases, centre the target vertically.
  - **Keyboard:**
    - Arrow keys on a focused `.trcard` move focus to the nearest card left,
      right, up or down by `col`/`row`.
    - `+` and `-` zoom.
    - Bring a focused card into view by adjusting `TREE_VIEW`.
  - Respect `prefers-reduced-motion`: no animated transitions.

- [ ] **Step 4: Run the checks and confirm all pass**

  Expected: `DONE 10 passed, 0 failed`.

  Manual check in the preview at the mobile preset (375 px):
  - One-finger drag pans, and the page behind doesn't move.
  - The zoom buttons can be reached.
  - Then reset the viewport to the desktop preset.

- [ ] **Step 5: Commit**

  ```bash
  git add index.html tests/tree.html
  git commit -m "Add pan, zoom and keyboard to goal tree"
  ```

### Task 4: Entry point, version note, final check

**Files:**
- Modify: `index.html`
  - `openPath` (around line 3419): add the button after the `pmnow` line.
  - The version history list (around line 935): add a new entry.

**Interfaces:**
- Consumes: `openTree` (Task 2)

- [ ] **Step 1: Add a check**

  ```js
  check('Path to panel has a Show as tree button that opens the tree', () => {
    const t = W.eval('KEYIDX["tech_titans"]'); W.eval(`openPath(${t})`);
    const b = [...W.document.querySelectorAll('#pathov button')].find(b => b.textContent === 'Show as tree');
    assert(b); b.click(); assert(!W.document.getElementById('treeov').hidden && W.eval('TREE_OPEN') === t);
    W.eval('closeTree(); closePath()');
  });
  ```

- [ ] **Step 2: Run it and confirm it fails**

  Expected: `DONE 10 passed, 1 failed`.

- [ ] **Step 3: Add the button and the version note**

  - The button is `<button class="hbtn trbtn" data-tree="${i}">Show as tree</button>`,
    and its click calls `openTree`.
  - Add the version entry above v0.29.1: `<li><b>v0.30.0</b> Goal tree: open
    any tech's path as a tree (Path to → Show as tree).</li>`. Bump the
    `<summary>` version to `v0.30.0` and the date to the commit date.

- [ ] **Step 4: Full verification**

  - `tests/tree.html` shows `DONE 11 passed, 0 failed`.
  - In the preview, check:
    - vanilla only (ACOT and Giga off in the empire settings);
    - ACOT and Giga on;
    - one imported-mod tech, if a test mod folder is available (otherwise
      record that this was not covered);
    - dark and light themes;
    - mobile preset.
  - No console errors.

- [ ] **Step 5: Commit**

  ```bash
  git add index.html tests/tree.html
  git commit -m "Add Show as tree to the Path to panel (v0.30.0)"
  ```

  Don't push. Pushing to `main` deploys to stellarisrt.site, and the user
  decides when.
