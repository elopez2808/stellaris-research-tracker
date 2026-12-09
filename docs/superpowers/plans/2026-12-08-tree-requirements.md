# Tree Requirements Pop-out Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Tapping a card in the tree opens a pop-out beside it listing what that tech still needs before it can show up as a research option.

**Architecture:** A pure function `treeReqs(i)` turns existing data (`x.p`, `x.any`, `x.pa`, `x.pmiss`, `req`/`tierCount`, `x.pot`, `stepState`) into checklist rows. A single pop-out element lives inside `#treeov`, positioned in screen space from the selected card's rect, and is refreshed whenever the tree re-renders or pans/zooms.

**Tech Stack:** Vanilla JS and CSS inside `index.html` (one IIFE); tests in `tests/tree.html` run by `tests/run.sh`.

**Spec:** `docs/superpowers/specs/2026-12-08-tree-requirements-design.md`

## Global Constraints

- Tree only; main-page cards are unchanged. No change to card size or tree layout.
- ✓ = met, ✗ = not met yet. Tier row hidden for tiers 0–1.
- Tier wording: `Tier {t} is open` / `Tier {t} opens after {n} more {Area} Tier {t-1} tech(s) ({have}/{need})`.
- No-condition wording: `No empire conditions`. Unloaded mod prerequisite: `Needs a tech from a mod that isn't loaded`.
- Closing line reuses `stepState(i,O,E).txt`, except the `prereq` and `tier` states, which say `Random draw once the above are done` when `x.w>0`.
- Under 560px wide the pop-out is a bottom sheet of the tree.
- Esc closes the pop-out first, then the tree.
- Both skins (base tokens and `--c-*` tokens). Escape every tech/mod name with `esc()`.
- Version note v0.32.0; commits end with `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`; never push.

## Review Focus

1. Ticking a tech inside the pop-out: the tree re-renders and the pop-out stays on the same tech with updated ✓/✗ — test in Task 2.
2. Pan/zoom with the pop-out open: it follows the card and stays readable — test in Task 2 (position follows after `trZoomAt`).
3. A tech with an either/or group and a `pa` group: one row per group reading `One of: A or B`, ✓ if any done — test in Task 1.
4. Mod tech whose prerequisite isn't loaded (`x.pmiss`): ✗ row with the mod wording — test in Task 1.
5. Esc order and focus return to the card — test in Task 2.

---

### Task 1: `treeReqs(i)` checklist data

**Files:**
- Modify: `index.html` (after `stepState`, ~line 3476)
- Test: `tests/tree.html` (before the `/* ---------- Review fixes: URL hash on the real page` anchor)

**Interfaces:**
- Produces: `treeReqs(i:number) → {rows:[{ok:boolean,txt:string,kind:'tech'|'any'|'mod'|'tier'|'cond'}], how:string}`. Rows in order: one `tech` row per `x.p` entry (txt = tech name), one `any` row for `x.any` and per `x.pa` group (txt = `One of: A or B`), one `mod` row if `x.pmiss.length`, a `tier` row when `x.t>=2`, then `cond` rows (one per `x.pot` condition, txt via `say(c)`, ok via `ev(c,emp())`; or a single `{ok:true,txt:'No empire conditions'}`). `how` per Global Constraints. Researched techs: `rows` still built, `how='Researched'`.

- [ ] **Step 1: Write the failing checks**

```js
check('treeReqs lists earlier techs and the tier gate', () => {
  const r = W.eval('treeReqs(KEYIDX.tech_cruisers)');
  assert(r.rows.some(x => x.kind === 'tech' && x.txt === W.eval('T[KEYIDX.tech_destroyers].n')), 'needs Destroyers');
  const t = W.eval('T[KEYIDX.tech_cruisers].t');
  const tier = r.rows.find(x => x.kind === 'tier');
  assert(t >= 2 ? !!tier : !tier, 'tier row only for tier 2+');
  if (tier && !tier.ok) assert(/^Tier \d+ opens after \d+ more \w+ Tier \d+ techs? \(\d+\/\d+\)$/.test(tier.txt), tier.txt);
});
check('treeReqs ticks met rows and says when there are no conditions', () => {
  const c = W.eval('KEYIDX.tech_cruisers'), d = W.eval('KEYIDX.tech_destroyers');
  W.eval(`done.add(${d}); refreshVis()`);
  try { assert(W.eval(`treeReqs(${c})`).rows.find(x => x.kind === 'tech').ok, 'Destroyers ticked'); }
  finally { W.eval(`done.delete(${d}); refreshVis()`); }
  const plain = W.eval('T.findIndex(x=>!x.pot.length&&x.t>=2)');
  assert(W.eval(`treeReqs(${plain})`).rows.some(x => x.kind === 'cond' && x.ok && x.txt === 'No empire conditions'), 'no conditions');
});
check('treeReqs covers either/or groups, missing mod techs and event-only techs', () => {
  const a = W.eval('T.findIndex(x=>x.any.length||(x.pa||[]).length)');
  assert(/^One of: .+ or .+/.test(W.eval(`treeReqs(${a})`).rows.find(x => x.kind === 'any').txt), 'either/or row');
  const k = W.eval('T.findIndex(x=>x.t>=2)');
  W.eval(`T[${k}].pmiss=['tech_not_loaded']`);
  try { assert(W.eval(`treeReqs(${k})`).rows.some(x => x.kind === 'mod' && !x.ok && x.txt === "Needs a tech from a mod that isn't loaded"), 'mod row'); }
  finally { W.eval(`T[${k}].pmiss=[]`); }
  const ev0 = W.eval('T.findIndex(x=>x.w===0&&!done.has(x.i))');
  assert(/^Not a random draw/.test(W.eval(`treeReqs(${ev0})`).how), 'event-only');
});
```

- [ ] **Step 2: Run** `tests/run.sh` — Expected: `DONE 27 passed, 3 failed` (treeReqs is not defined).
- [ ] **Step 3: Implement `treeReqs(i)`** using `allOdds()`, `emp()`, `req(t)`, `tierCount(a,t-1)`, `AREAS`, `say`, `ev`, `stepState`, as specified in Interfaces. Plural: `tech` when n is 1, else `techs`.
- [ ] **Step 4: Run** `tests/run.sh` — Expected: `DONE 30 passed, 0 failed`.
- [ ] **Step 5: Commit** `git commit -am "Add treeReqs checklist data"`

### Task 2: the pop-out

**Files:**
- Modify: `index.html` — `treeEl()` markup, `.trcard` click branch (calls `treeSelect`), `trApply` (re-place), `openTree` (re-open after re-render), Esc capture listener (~3607), CSS next to `.trcard` rules.
- Test: `tests/tree.html`

**Interfaces:**
- Consumes: `treeReqs(i)` from Task 1; existing `treeSelect(i)`, `openTree`, `trApply`, `toggle`, `planToggle`, `planChanged`, `closeTree`, `showCard`.
- Produces: global `TREE_POP` (tech index or null); `trPopOpen(i)`, `trPopClose(refocus:boolean)`, `trPopPlace()`. Element `#trpop.trpop` inside `.trstage`, `role="dialog"`, `aria-labelledby` its title. Contains `h3` (tech name), `.trpopx` ✕ (`aria-label="Close details"`), `ul.trreq` with `li.ok`/`li.no` per row, `p.trhow`, and buttons `[data-mark]`, `[data-plan]`, `[data-card]` reusing the existing tree click handlers.

- [ ] **Step 1: Write the failing checks**

```js
check('tapping a tree card opens its requirements beside it', () => {
  W.eval('openTree(KEYIDX.tech_cruisers)');
  try {
    const c = W.document.querySelector(`#treeov .trcard[data-i="${key('tech_cruisers')}"]`);
    c.click();
    const p = W.document.getElementById('trpop');
    assert(p && !p.hidden, 'pop-out shown');
    assert(p.querySelector('h3').textContent === W.eval('T[KEYIDX.tech_cruisers].n'), 'title');
    assert(p.querySelectorAll('.trreq li').length === W.eval('treeReqs(KEYIDX.tech_cruisers).rows.length'), 'one li per row');
    const cr = c.getBoundingClientRect(), pr = p.getBoundingClientRect();
    assert(pr.left >= cr.right - 1 || pr.right <= cr.left + 1, 'beside the card, not over it');
    W.eval('trZoomAt(1.3,200,200)'); const cr2 = c.getBoundingClientRect(), pr2 = p.getBoundingClientRect();
    assert(Math.abs((pr2.top - cr2.top) - (pr.top - cr.top)) < 3, 'follows pan/zoom');
  } finally { W.eval('closeTree()'); }
});
check('ticking from the pop-out keeps it open with fresh marks', () => {
  W.eval('openTree(KEYIDX.tech_cruisers)'); const d = key('tech_destroyers');
  try {
    W.document.querySelector(`#treeov .trcard[data-i="${key('tech_cruisers')}"]`).click();
    W.document.querySelector(`#treeov .trcard[data-i="${d}"]`).click();
    W.document.querySelector('#trpop [data-mark]').click();
    assert(W.eval('done.has(' + d + ')') && W.eval('TREE_POP') === d, 'still on Destroyers after re-render');
    assert(!W.document.getElementById('trpop').hidden, 'still shown');
  } finally { W.eval(`done.delete(${d}); commit(); closeTree()`); }
});
check('Esc closes the pop-out first and returns focus to the card', () => {
  W.eval('openTree(KEYIDX.tech_cruisers)'); const k = key('tech_cruisers');
  try {
    const card = W.document.querySelector(`#treeov .trcard[data-i="${k}"]`); card.focus();
    card.dispatchEvent(new (W.document.defaultView.KeyboardEvent)('keydown', { key: 'Enter', bubbles: true }));
    assert(!W.document.getElementById('trpop').hidden, 'Enter opens');
    W.dispatchEvent(new (W.document.defaultView.KeyboardEvent)('keydown', { key: 'Escape', bubbles: true }));
    assert(W.document.getElementById('trpop').hidden && W.eval('TREE_OPEN') != null, 'pop-out closed, tree open');
    assert(W.document.activeElement.dataset.i == k, 'focus back on card');
  } finally { W.eval('closeTree()'); }
});
```

(`W.dispatchEvent` dispatches on the test frame's window; use the frame's window object as the other checks do.)

- [ ] **Step 2: Run** `tests/run.sh` — Expected: `DONE 30 passed, 3 failed`.
- [ ] **Step 3: Implement.** Card click/Enter: `treeSelect(i); trPopOpen(i)`; a second tap on the same card leaves it open. `trPopPlace()`: right of the card rect + 10px, else left; clamp top inside the stage; under 560px add class `sheet` (fixed to the stage bottom, full width) and skip placement. Call `trPopPlace()` at the end of `trApply`. `openTree` re-render: if `TREE_POP` is still in the graph, re-open it, else close. Tapping empty stage (not a drag) closes. Esc listener: if `TREE_POP!=null` close the pop-out and refocus the card, else the existing close. Font size stays fixed (pop-out is not inside the scaled `.trworld`).
- [ ] **Step 4: Run** `tests/run.sh` — Expected: `DONE 33 passed, 0 failed`.
- [ ] **Step 5: Commit** `git commit -am "Show a requirements pop-out on tree cards"`

### Task 3: help text, version, verification

**Files:** Modify `index.html` (how-to "Plan a route." item, version summary + vlog).

- [ ] **Step 1:** Append to the "Plan a route." help item: ` Tap a tech in the tree to see what it still needs.` Version summary → `v0.32.0`; new vlog entry first: `<li><b>v0.32.0</b> Tree: tap a tech to see what it still needs (earlier techs, tier, empire conditions).</li>`.
- [ ] **Step 2:** `tests/run.sh` — Expected: `DONE 33 passed, 0 failed`.
- [ ] **Step 3:** In the browser pane at desktop and 375px: open a plan tree, tap cards in several tiers, pan/zoom, tick from the pop-out, Esc twice; check both skins' contrast and that no console errors appear.
- [ ] **Step 4: Commit** `git commit -am "Tree requirements: help text and v0.32.0 note"`
