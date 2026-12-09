# Tree requirements pop-out: design

Date: 8 Dec 2026 · Status: awaiting approval · Builds on: 2026-12-08-tech-tree-design.md (stages 1–2, live as v0.31.0)

## Intent
When planning a route in the tree, players want to see at a glance everything standing between them
and a tech appearing as a research option. Example: "Tier 3 opens after 4 more Engineering Tier 2 techs".
Today a tree card shows one status line, and tapping it only highlights the techs it needs.

## What it does
Tapping a tree card (in a single tech's tree or the plan tree) opens a small pop-out beside it with a
checklist. ✓ means met, ✗ means not met yet:

1. **Earlier techs:** each required tech, ✓ or ✗. An either/or group shows as "one of: A, B", ✓ if any is done.
2. **Tier:** "✓ Tier 3 is open", or "✗ Tier 3 opens after 4 more Engineering Tier 2 techs (2/6)".
   Uses the existing `req(t)`/`tierCount(a,t)` rules, so ACOT's tier numbers are respected. Hidden for tiers 0–1.
3. **Empire conditions:** "✓ No empire conditions", or each `pot` condition ✓/✗ in the site's existing wording.
4. **How it shows up** (one closing line): the current chance if it's in the draw now, "Random draw once the above are
   done", "Not a random draw · comes from events, special projects or other unlocks", or "Blocked while …"
   when a modifier sets its weight to zero. Researched techs just say "Researched".

The pop-out has the tech name, a ✕, and buttons for the actions already on the card: mark researched, plan ☆
and open card ↗. Tapping the card keeps highlighting what it needs, as it does now.

## Behaviour
- **Placement:** beside the card, to the right, or to the left if there's no room. It moves with pan/zoom and
  stays a readable size at any zoom. On screens under 560px it slides up from the bottom of the tree instead.
- **Closing:** ✕, Esc (closes the pop-out first, then the tree), tapping empty space, or tapping another card,
  which moves the pop-out to that card.
- **Updates:** ticking something in the tree re-renders, and the pop-out stays open on the same tech with fresh ✓/✗.
- **Keyboard:** Enter on a focused card opens it, and focus moves into the pop-out; closing returns focus to the card.
- **Mods:** works the same for imported mod techs; a prerequisite from a mod that isn't loaded shows
  "✗ Needs a tech from a mod that isn't loaded".

## Non-goals
- Boosts and "Raise your odds" (already in the Path to panel).
- Changing card size or the tree layout.
- The cards on the main page (this is tree-only).

## Approaches considered
- **Pop-out beside the card (chosen by you):** closest to "click the card to expand"; can briefly cover neighbours.
- Fixed panel at the bottom of the tree: never covers anything, but sits away from the card you tapped.
- Growing the card in place: ruled out, since the tree's grid layout would make it cover cards and lines.

## Left to the builder
Exact styling (matching both skins), arrow/pointer on the pop-out, and the precise wording of ✓ lines.
