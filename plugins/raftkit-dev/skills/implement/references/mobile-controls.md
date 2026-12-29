# Mobile release controls

Every iOS and Android app ships maintenance mode (M1), forced update (M2) and optional update (M3), run from configuration that works without the product's main backend (M4), whether or not the story mentions them. `ui/references/recipe-mobile-release-controls.md` defines each. Each `mobile app:` line from `mobile-controls.mjs` is one app to handle.

## Judge

`check needed` → read the app's launch path, version checks and configuration client, once. `recorded` → use the record; re-judge only when this run builds the controls or their story is done.

Per control and platform: **PASS** with named evidence, a test that ran or a QA result; **FAIL** when it is absent or breaks the recipe; **UNVERIFIED** when code suggests it but nothing proves it, or it cannot be read. M4 is FAIL when configuration passes through the product's main backend, even on a separate URL or through a third-party SDK. R1 is judged the same way, reported apart and never called missing.

## Record

Write `.raftkit/mobile-controls.json` after the plan record's commit and commit it alone, `chore: record mobile release controls`; in plan mode, write nothing.

```json
{ "apps": [{ "path": "apps/mobile", "platforms": ["ios", "android"], "operator": "<who publishes changes>",
  "source": { "provider": "<service>", "files": ["<repo path that reads it>"] },
  "controls": { "M1": { "ios": { "result": "PASS", "evidence": "<test or QA result>" }, "android": { "result": "UNVERIFIED", "evidence": "<what is unproven>" } } } }] }
```

`path` is the one the script printed; `controls` holds M1 to M4 and R1.

## Report, at the run's stop

Any FAIL, then each UNVERIFIED, then a first or changed all-PASS:

```output
Mobile controls missing on <platforms>: <list>. Every mobile app needs these before release. A story for them is drafted below.
Mobile controls: M<n> UNVERIFIED on <platform> — <what could not be read>. Name the configuration source, or approve the drafted story.
Mobile controls: M1–M4 PASS on <platforms>. R1: <present or not implemented>.
```

A gap never stops the run or enters its diff: this story gains no control code unless its own `[AC]`s ask for it. `setup` prints the lines without their story sentence or clause and drafts nothing.

## The controls story

One per app, titled `Add maintenance mode and update controls to <app>`. Search this story's Asana project for that title first; found → link it instead of drafting. The story in hand is that story → build it, no draft.

Otherwise draft it in full from the live Feature Template already fetched, with the recipe's `[AC]`s as its subtasks, and copy, store links, operator and provider as open questions where no source gives them. It is its own labelled item at the stop: created only when the developer's go includes it, never before.
