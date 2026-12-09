# Tech Tree Stage 2 (Pinned Goals) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Players pin goals to each campaign. A plan tree shows the combined
route to every goal, and the normal cards show which techs are on the plan.

**Architecture:** All new code goes into `index.html`, beside the stage 1 tree
code (the "goal tree" section, after `stepState`).

- **Plan data** is an array of tech keys on the campaign object
  (`S.camps[S.cur].plan`), saved by the existing `commit()`. Backup codes and
  campaign files already serialize the whole campaign, so they carry it.
- **The plan tree** reuses the stage 1 overlay. `treeGraph` accepts several
  targets, and `openTree` gains a plan mode that shows a goal list above the
  stage.

**Tech Stack:** Vanilla JS, CSS and SVG in one HTML file. Tests run in
`tests/tree.html` through `tests/run.sh` (headless Chrome against the preview
server on port 8791).

**Spec:** `docs/superpowers/specs/2026-12-08-tech-tree-design.md` ("Stage 2:
pinned goals" and "Calls made without asking").

## Global Constraints

- The plan is stored per campaign as **tech keys**, in plan order:
  `S.camps[S.cur].plan = ["tech_titans", …]`.
  - Unknown keys (from a mod that isn't loaded) are kept, never dropped, but they
    aren't shown.
  - No other storage. The plan must survive the backup code
    (`'STR1:'+b64e(JSON.stringify(S))`) and campaign files unchanged.
- **The "on plan" set** is every goal plus every index in `stepsTo(goal).list`
  for each visible goal. Either/or options that `stepsTo` didn't pick are *not*
  on the plan.
- A researched goal stays in the plan, ticked, until the player removes it or
  presses **Clear finished**.
- Copy, exactly:
  - Toggle buttons: `Add to plan` / `Remove from plan`
  - Card tags: `Plan goal` and `On plan`
  - Header button: text `Plan`, plus a count badge; `aria-label="Your plan"`
  - Plan tree title: `Your plan`
  - Filter chip: `On plan only` (the filter summary shows `On plan`)
  - Clear button: `Clear finished`
  - Empty state: `No goals yet. Tap ☆ on any card, or use Add to plan in its Path to panel.`
- Card star button: `☆` when the tech isn't a goal and `★` when it is,
  `aria-pressed` set to match, and `aria-label="Add <name> to plan"` /
  `"Remove <name> from plan"`. Clicking it or pressing Enter/Space on it must
  never tick the card.
- Version entry: `v0.31.0 Plan: pin goals, see the combined route as a tree, and
  spot plan techs on the cards.`

## Review Focus

- **Switching campaigns:** the header count, tags and plan tree follow the new
  campaign's plan. (Test in Task 1.)
- **A goal from a mod that is switched off:** it's hidden from the tree and the
  count but stays in storage, and comes back when the mod is switched on.
  (Test in Task 1.)
- **The card star:** a click or keypress adds the goal and doesn't tick the
  card. (Test in Task 3.)
- **Goals that share prerequisites:** each shared tech is drawn once. (Test in
  Task 2.)
- **Ticking the last step of a goal inside the plan tree:** the goal shows as
  done and stays listed, and `Clear finished` removes it. (Test in Task 2.)

---

### Task 1: Plan data

**Files:**
- Modify: `index.html`. Add the functions right before `treeGraph`.
- Modify: `tests/tree.html`

**Interfaces:**
- Produces:
  - `planKeys() -> string[]`: the current campaign's array, created if missing.
    This is the live array, so mutating it then calling `commit()` saves it.
  - `planGoals() -> number[]`: indices of keys that resolve through `KEYIDX` and
    pass `vis()`, in plan order.
  - `planHas(i:number) -> boolean`
  - `planToggle(i:number) -> void`: adds at the end or removes, then `commit()`.
  - `planMove(i:number, d:-1|1) -> void`: swaps with the neighbouring *visible*
    goal, then `commit()`.
  - `planClearDone() -> void`: removes the keys of researched goals, then
    `commit()`.
  - `planSteps() -> Set<number>`: the on-plan set (see Global Constraints).

- [ ] **Step 1: Write the failing checks**

  ```js
  check('plan add, order, move and remove', () => {
    W.eval('planKeys().length=0');
    const a = key('tech_titans'), b = key('tech_lasers_3');
    W.eval(`planToggle(${a}); planToggle(${b})`);
    assert(JSON.stringify(W.eval('planGoals()')) === JSON.stringify([a, b]));
    W.eval(`planMove(${b}, -1)`); assert(W.eval('planGoals()')[0] === b, 'moved up');
    W.eval(`planToggle(${a})`); assert(!W.eval(`planHas(${a})`), 'removed');
    W.eval('planKeys().length=0; commit()');
  });
  check('plan steps are goals plus their chains, not unpicked options', () => {
    W.eval('planKeys().length=0'); const t = key('tech_titans'); W.eval(`planToggle(${t})`);
    const s = W.eval('[...planSteps()]'), chain = W.eval(`stepsTo(${t}).list`);
    assert(s.includes(t) && chain.every(j => s.includes(j)), 'chain on plan');
    const unpicked = W.eval(`(()=>{const g=stepsTo(${t}).groups.find(g=>g.for===${t});return g?g.opts.filter(o=>o!==g.pick):[]})()`);
    assert(unpicked.every(j => !s.includes(j) || chain.includes(j)), 'unpicked option not on plan');
    W.eval('planKeys().length=0; commit()');
  });
  check('plan survives the backup code and keeps unknown keys', () => {
    W.eval(`planKeys().length=0; planKeys().push('tech_titans','tech_from_missing_mod'); commit()`);
    const code = W.eval(`'STR1:'+b64e(JSON.stringify(S))`);
    W.eval('planKeys().length=0; commit()');
    W.eval(`adopt(JSON.parse(b64d(${JSON.stringify(code)}.slice(5)))); commit()`);
    assert(JSON.stringify(W.eval('planKeys()')) === '["tech_titans","tech_from_missing_mod"]', W.eval('JSON.stringify(planKeys())'));
    assert(W.eval('planGoals()').length === 1, 'unknown key hidden');
    W.eval('planKeys().length=0; commit()');
  });
  check('plan follows the campaign', () => {
    W.eval(`planKeys().length=0; planToggle(KEYIDX.tech_titans)`);
    const cur = W.eval('S.cur');
    W.eval(`S.camps['Plan test']={dk:''}; S.cur='Plan test'; loadDone()`);
    assert(W.eval('planGoals()').length === 0, 'new campaign has an empty plan');
    W.eval(`S.cur=${JSON.stringify(cur)}; delete S.camps['Plan test']; loadDone()`);
    assert(W.eval('planGoals()').length === 1, 'plan back');
    W.eval('planKeys().length=0; commit()');
  });
  check('goal from a switched-off mod is hidden but kept', () => {
    const g = W.eval(`T.find(x=>x.mod==='g').k`);
    W.eval(`planKeys().length=0; planKeys().push(${JSON.stringify(g)}); emp().mods.g=false; refreshVis()`);
    try {
      assert(W.eval('planGoals()').length === 0, 'hidden');
      assert(W.eval('planKeys()').length === 1, 'kept');
    } finally { W.eval('emp().mods.g=true; refreshVis(); planKeys().length=0; commit()'); }
  });
  ```

- [ ] **Step 2: Run them and confirm they fail**

  Run: `tests/run.sh`
  Expected: `DONE 13 passed, 5 failed`, each failing with `planKeys is not
  defined`.

- [ ] **Step 3: Implement the seven functions**

- [ ] **Step 4: Run and confirm they pass**

  Expected: `DONE 18 passed, 0 failed`.

- [ ] **Step 5: Commit**

  ```bash
  git add index.html tests/tree.html
  git commit -m "Add per-campaign plan of goals"
  ```

### Task 2: Plan tree and plan buttons

**Files:**
- Modify: `index.html` in four places:
  - `treeGraph`: accept `number|number[]`.
  - `openTree`: add plan mode.
  - `openPath`: add the toggle button.
  - The header bar (next to `#helpBtn`): add the `Plan` button.
- Modify: `tests/tree.html`

**Interfaces:**
- Consumes: Task 1 functions; stage 1's `treeGraph`, `treeLayout`, `openTree`
  and `closeTree`.
- Produces:
  - `treeGraph(targets:number|number[])`: the union over targets. A tech or link
    shared by several goals appears once. Either/or `picked` comes from the
    goal whose `stepsTo` produced the group. One number behaves exactly as
    before.
  - `openPlanTree() -> void`: sets `TREE_OPEN='plan'` and draws
    `treeGraph(planGoals())`.
    - Each goal card is starred with its 1-based plan number (`★1`). Only a
      goal gets a star.
    - Above the stage, a `.trplan` list names each goal with `↑` `↓` `✕`
      buttons (`data-pmove="<i>:-1|1"`, `data-pdel="<i>"`) and a
      `Clear finished` button (`data-pclear`).
    - With no visible goals, the stage shows the empty-state copy and no
      cards.
  - In plan mode, the tree's tick button still redraws through
    `openPlanTree()`. Ticking re-renders with the same `TREE_OPEN` value.
  - The hash for plan mode is `#tree=plan`, and `treeFromHash` handles `plan`.
  - The `#planBtn` header button (`class="round raised"`, same pattern as
    `#helpBtn`) contains `<b id="planN">` with the visible goal count, and is
    hidden when the count is 0 (`hidden` attribute). `renderTop()` updates it.
  - Path to panel: under `Show as tree`, a second button,
    `<button class="hbtn" data-plan="<i>">Add to plan|Remove from plan</button>`.
    Clicking it toggles the goal and re-renders the panel.
  - Tree cards (both modes) get a `☆`/`★` button `.trplanb[data-plan=<i>]`
    before `↗`. Clicking it toggles the goal and redraws.

- [ ] **Step 1: Write the failing checks**

  ```js
  check('plan tree draws shared prerequisites once', () => {
    W.eval('planKeys().length=0'); W.eval('planToggle(KEYIDX.tech_titans); planToggle(KEYIDX.tech_juggernaut)');
    W.eval('openPlanTree()');
    try {
      const ids = [...W.document.querySelectorAll('#treeov .trcard')].map(c => +c.dataset.i);
      assert(new Set(ids).size === ids.length, 'no duplicate cards');
      assert(ids.includes(key('tech_battleships')), 'shared prerequisite drawn');
      assert(W.document.getElementById('trtitle').textContent === 'Your plan');
      assert(W.document.querySelectorAll('#treeov .trplan [data-pdel]').length === 2, 'goal list');
    } finally { W.eval('closeTree(); planKeys().length=0; commit()'); }
  });
  check('finished goal stays until Clear finished', () => {
    W.eval('planKeys().length=0'); const t = key('tech_lasers_3'); W.eval(`planToggle(${t}); openPlanTree()`);
    try {
      W.document.querySelector(`#treeov .trcard[data-i="${t}"] [data-mark]`).click();
      assert(W.eval(`planHas(${t})`) && W.document.querySelector(`#treeov .trcard[data-i="${t}"]`).classList.contains('done'), 'kept and done');
      W.document.querySelector('#treeov [data-pclear]').click();
      assert(!W.eval(`planHas(${t})`), 'cleared');
    } finally { W.eval('closeTree(); planKeys().length=0; commit()'); }
  });
  check('Path to panel toggles the plan', () => {
    W.eval('planKeys().length=0'); const t = key('tech_titans'); W.eval(`openPath(${t})`);
    try {
      const b = () => W.document.querySelector(`#pathov [data-plan="${t}"]`);
      assert(b().textContent === 'Add to plan'); b().click();
      assert(W.eval(`planHas(${t})`) && b().textContent === 'Remove from plan', 'added');
      assert(!W.document.getElementById('planBtn').hidden && W.document.getElementById('planN').textContent === '1', 'header count');
    } finally { W.eval('closePath(); planKeys().length=0; commit(); renderTop()'); }
  });
  check('empty plan shows how to add goals', () => {
    W.eval('planKeys().length=0; openPlanTree()');
    try {
      assert(W.document.querySelector('#treeov .trstage').textContent.includes('No goals yet.'));
      assert(W.document.querySelectorAll('#treeov .trcard').length === 0);
    } finally { W.eval('closeTree()'); }
  });
  ```

- [ ] **Step 2: Run them and confirm they fail**

  Expected: `DONE 18 passed, 4 failed`.

- [ ] **Step 3: Implement**

  In plan mode, the eyebrow reads `Plan · <n> goal(s)` and the legend stays.
  On narrow screens, `trFit` fits the last two columns, as for a single goal.

- [ ] **Step 4: Run and confirm they pass**

  Expected: `DONE 22 passed, 0 failed`.

- [ ] **Step 5: Commit**

  ```bash
  git add index.html tests/tree.html
  git commit -m "Add plan tree and plan buttons"
  ```

### Task 3: Plan on the cards

**Files:**
- Modify: `index.html`
  - The card template in `renderBands` (the `<div class="card…">` string): add
    the star button and the tag.
  - The filter markup: add the chip after `#readyOnly`.
  - `F`: add `planOnly:false`.
  - The `renderBands` filter: add the plan-only rule.
  - The filter summary in `renderTop`.
  - The card click handler, the card keydown handler and the long-press
    `pointerdown`: guard against `[data-plan]`.
- Modify: `tests/tree.html`

**Interfaces:**
- Consumes: `planHas`, `planSteps`, `planToggle` (Task 1)
- Produces:
  - Card star `<button class="pstar" data-plan="<i>" …>` placed after
    `.tick`. Its CSS sits next to the `.card .tick` rules, so it appears under
    the tick in both skins.
  - In the card's `.meta`, the tag `<span class="ptag">Plan goal</span>` for a
    goal, or `On plan` for a plan step that isn't a goal.
  - Compute `planSteps()` once per `renderBands` call, not once per card.
  - `F.planOnly` hides cards not in `planSteps()`.

- [ ] **Step 1: Write the failing checks**

  ```js
  check('card star adds a goal without ticking the card', () => {
    W.eval('planKeys().length=0; selectArea("e"); renderBands()');
    const t = key('tech_destroyers');
    const star = () => W.document.querySelector(`#bands .card[data-i="${t}"] [data-plan]`);
    star().click();
    assert(W.eval(`planHas(${t})`) && !W.eval(`done.has(${t})`), 'click: goal, not ticked');
    star().dispatchEvent(new W.document.defaultView.KeyboardEvent('keydown', { key: 'Enter', bubbles: true }));
    assert(!W.eval(`done.has(${t})`), 'Enter on star does not tick');
    W.eval('planKeys().length=0; commit(); renderBands()');
  });
  check('cards show plan tags and On plan only filters', () => {
    W.eval('planKeys().length=0; selectArea("e"); planToggle(KEYIDX.tech_cruisers); renderBands()');
    try {
      const card = k => W.document.querySelector(`#bands .card[data-i="${key(k)}"]`);
      assert(card('tech_cruisers').querySelector('.ptag').textContent === 'Plan goal');
      assert(card('tech_destroyers').querySelector('.ptag').textContent === 'On plan');
      W.document.getElementById('planOnly').click();
      const shown = [...W.document.querySelectorAll('#bands .card')].map(c => +c.dataset.i);
      const steps = W.eval('[...planSteps()]');
      assert(shown.length > 0 && shown.every(i => steps.includes(i)), 'only plan cards');
      W.document.getElementById('planOnly').click();
    } finally { W.eval('planKeys().length=0; commit(); renderBands()'); }
  });
  ```

- [ ] **Step 2: Run them and confirm they fail**

  Expected: `DONE 22 passed, 2 failed`.

- [ ] **Step 3: Implement**

- [ ] **Step 4: Run and confirm they pass**

  Expected: `DONE 24 passed, 0 failed`.

- [ ] **Step 5: Commit**

  ```bash
  git add index.html tests/tree.html
  git commit -m "Show plan on cards and add On plan only filter"
  ```

### Task 4: Help text, version note, final check

**Files:**
- Modify: `index.html`
  - The how-to list: add one step after "Check the draw.", reading `<li><b>Plan
    a route.</b> Tap ☆ on a card, or use <em>Add to plan</em> in its Path to
    panel. The <em>Plan</em> button at the top shows every goal's route as one
    tree, and <em>On plan only</em> filters the cards.</li>`
  - The version history: bump the summary to `v0.31.0`, set the date to the
    commit date, and add the entry from Global Constraints.

- [ ] **Step 1: Make the edits.** This task has no new behaviour, so it has no
  new test.

- [ ] **Step 2: Full verification**
  - `tests/run.sh` gives `DONE 24 passed, 0 failed`.
  - The same page in the browser pane gives the same result.
  - Check by hand in the preview:
    - add goals from a card star, the Path to panel and a tree card;
    - reorder and remove goals in the plan tree;
    - switch campaign and back;
    - copy a backup code and restore it;
    - mobile preset;
    - no console errors.

- [ ] **Step 3: Commit**

  ```bash
  git add index.html
  git commit -m "Plan: help text and version note (v0.31.0)"
  ```

  Don't push. Pushing to `main` deploys, and the user decides when.
