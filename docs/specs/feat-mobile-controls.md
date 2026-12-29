# feat/mobile-controls — plan record

Story: https://app.asana.com/1/1194107417268910/project/1217718419015746/task/1221893724035484

## Acceptance criteria

<!-- plan-table sha256: 2297f82a242ad6e25b3881271f5a28edf2752b78aa3e6fa53a40bee01c4cf054 -->
| # | [AC] | Test file | Source files |
|---|---|---|---|
| 1 | [AC] Happy path - implement on any story in a repo with a mobile app checks M1 to M4 before planning, without the story mentioning them | `tests/mobile-controls.test.sh` | `plugins/raftkit-dev/scripts/mobile-controls.mjs`, `plugins/raftkit-dev/skills/implement/SKILL.md`, `plugins/raftkit-dev/skills/implement/references/mobile-controls.md` |
| 2 | [AC] Detection - iOS and Android apps are found in Expo, bare React Native, Flutter and native repos, including inside monorepos | `tests/mobile-controls.test.sh` | `plugins/raftkit-dev/scripts/mobile-controls.mjs` |
| 3 | [AC] Web-only - a repo with no mobile app gets no mobile-controls output from implement or setup | `tests/mobile-controls.test.sh` | `plugins/raftkit-dev/scripts/mobile-controls.mjs` |
| 4 | [AC] Missing controls - the run's single stop shows the missing-controls line and a full drafted story with criteria for M1 to M4 | `tests/mobile-controls.test.sh` | `plugins/raftkit-dev/skills/implement/SKILL.md`, `plugins/raftkit-dev/skills/implement/references/mobile-controls.md`, `plugins/raftkit-dev/skills/ui/references/recipe-mobile-release-controls.md` |
| 5 | [AC] Permission boundary - the controls story is created in Asana only on the developer's go | `tests/mobile-controls.test.sh` | `plugins/raftkit-dev/skills/implement/references/mobile-controls.md` |
| 6 | [AC] Scope - a story that does not ask for the controls gains no control code in its diff | `tests/mobile-controls.test.sh`, `tests/scope-check.test.sh` | `plugins/raftkit-dev/skills/implement/references/mobile-controls.md`, `plugins/raftkit-dev/scripts/scope-check.mjs`, `plugins/raftkit-dev/skills/scope-guard/SKILL.md` |
| 7 | [AC] Limits - an app that already has a controls story on the board gets a link to it, not a second story | `tests/mobile-controls.test.sh` | `plugins/raftkit-dev/skills/implement/references/mobile-controls.md` |
| 8 | [AC] Independence - configuration that passes through the product's main backend is reported as M4 FAIL | `tests/mobile-controls.test.sh` | `plugins/raftkit-dev/skills/implement/references/mobile-controls.md` |
| 9 | [AC] Error state - a control that cannot be determined is reported UNVERIFIED with the exact line in section 7, and the run continues | `tests/mobile-controls.test.sh` | `plugins/raftkit-dev/skills/implement/references/mobile-controls.md` |
| 10 | [AC] Record - results and evidence are written to .raftkit/mobile-controls.json, and a run with M1 to M4 recorded as PASS adds no output | `tests/mobile-controls.test.sh` | `plugins/raftkit-dev/scripts/mobile-controls.mjs`, `plugins/raftkit-dev/skills/implement/references/mobile-controls.md` |
| 11 | [AC] Stale record - when the configuration source named in the record no longer exists in the repo, the check runs again | `tests/mobile-controls.test.sh` | `plugins/raftkit-dev/scripts/mobile-controls.mjs` |
| 12 | [AC] Recipe, access order - the recipe requires forced update, maintenance, optional update, then normal access, in that priority | `tests/mobile-controls.test.sh` | `plugins/raftkit-dev/skills/ui/references/recipe-mobile-release-controls.md`, `plugins/raftkit-dev/skills/ui/SKILL.md` |
| 13 | [AC] Recipe, lifecycle - the recipe requires checks on launch, resume, reconnect and return from the store, and continued refresh while blocked | `tests/mobile-controls.test.sh` | `plugins/raftkit-dev/skills/ui/references/recipe-mobile-release-controls.md` |
| 14 | [AC] Recipe, failure - the recipe requires a bounded timeout, last valid settings, retry, and entry when no valid settings exist | `tests/mobile-controls.test.sh` | `plugins/raftkit-dev/skills/ui/references/recipe-mobile-release-controls.md` |
| 15 | [AC] Recipe, settings - the recipe requires per-platform versions compared numerically, and rejects malformed values and recommended below minimum | `tests/mobile-controls.test.sh` | `plugins/raftkit-dev/skills/ui/references/recipe-mobile-release-controls.md` |
| 16 | [AC] Real-time delivery - R1 is reported separately and never listed as missing | `tests/mobile-controls.test.sh` | `plugins/raftkit-dev/scripts/mobile-controls.mjs`, `plugins/raftkit-dev/skills/implement/references/mobile-controls.md` |
| 17 | [AC] Evidence - the controls story's PR lists M1 to M4 per platform as PASS, FAIL or UNVERIFIED, and PASS always names its test evidence | `tests/mobile-controls.test.sh` | `plugins/raftkit-dev/scripts/mobile-controls.mjs`, `plugins/raftkit-dev/skills/implement/references/pr.md` |
| 18 | [AC] Setup - setup reports the same check in its plan | `tests/mobile-controls.test.sh` | `plugins/raftkit-dev/skills/setup/SKILL.md` |
| 19 | [AC] Old recipe - the auto-update recipe no longer covers mobile, and its web behaviour is unchanged | `tests/mobile-controls.test.sh` | `plugins/raftkit-dev/skills/ui/references/recipe-in-app-auto-update.md` |

Also touched, for the repo's own gates: `tests/budgets.json`, `plugins/raftkit-dev/.claude-plugin/plugin.json`.

Do NOT build: the controls in any existing app; a release-blocking gate; a shared configuration service or SDK; changes to the web update behaviour; changes to the working agreement, which is awaiting founder sign-off.

## Codebase map

`implement` runs its intake in one turn and calls the plugin's scripts by `${CLAUDE_PLUGIN_ROOT}`, which is substituted in `SKILL.md` only, so the script call sits there and the judgment sits in a reference file. `scripts/mobile-controls.mjs` is a pure reader in the style of `setup/scripts/detect-toolchain.mjs`: it finds mobile apps, reads the committed record and prints one line per app that needs attention, or nothing. Silence is the carry-on signal for both callers.

Judging a control needs code reading, so the agent does it, by `implement/references/mobile-controls.md`, and writes `.raftkit/mobile-controls.json`, the pattern `.raftkit/hasura.json` set. The script never writes it. That record would land in an unrelated story's diff, so `scope-check.mjs` and `scope-guard` exempt it the way they exempt the plan record; nothing else about scope changes.

The missing controls become a drafted story at the existing stop. Its criteria come from the new recipe, `ui/references/recipe-mobile-release-controls.md`, which `ui` also loads when that story is built. The older auto-update recipe keeps its web half: its version endpoint belongs to the app's own backend, which M4 rules out on mobile.

Tests: `bash tests/mobile-controls.test.sh`, then `bash tests/run-all.sh` and `BASE_REF=main bash scripts/validate.sh`.

## Clarifications

- The story's `Do NOT build:` line names two client apps; this public record says "any existing app".
- The missing-controls line ends "A story for them is drafted below." `setup` drafts no story, so it prints the line without that sentence.
