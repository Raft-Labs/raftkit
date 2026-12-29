# Recipe · mobile release controls

**Version: v1**

Maintenance mode, forced update and optional update for iOS and Android, run from a configuration source that works while the product's own backend is down. Any framework, any provider.

## Applies when

The story builds any of these controls on a mobile app. Every mobile app needs M1 to M4 before release; `implement` drafts their story when they are missing.

| ID | Control | Requirement |
|---|---|---|
| M1 | Maintenance mode | An operator blocks and restores access remotely, with no new build |
| M2 | Forced update | A minimum version per platform; older versions stay blocked until updated or the minimum is lowered |
| M3 | Optional update | A recommended version per platform; the prompt can be dismissed |
| M4 | Independent configuration | Reads, writes and rollbacks work with the product's servers, sign-in, tokens and database down |
| R1 | Real-time delivery | Recommended: open foreground sessions get changes at once. Report it apart; its absence blocks nothing |

## Configuration

Keys: `maintenance_enabled`, and `minimum_version_<platform>` and `recommended_version_<platform>` for `ios` and `android`.

- A third-party SDK or separate URL that routes through the product's main backend fails M4.
- Bundle the blocking screens, messages and store links in the app.
- Read the installed binary's version; an over-the-air update does not change it. Compare numeric components in order, one format per platform. A build number alone never compares with `1.4.0+282`.
- Reject malformed values, and `recommended` below `minimum`; keep the last valid configuration.
- Before raising a minimum, confirm the release is in the store for every affected user, and keep the previous values for rollback.

## Access decision

Render only the first match, above navigation.

| Priority | State | Condition | Behaviour |
|---|---|---|---|
| 1 | Forced update | `installed < minimum` | Non-dismissible screen that opens the right store listing. Still blocked on return without updating. Retry when the store fails to open |
| 2 | Maintenance | `maintenance_enabled` | Full-screen message in place of navigation; re-evaluate when it ends |
| 3 | Optional update | `minimum ≤ installed < recommended` | Prompt on the first usable screen, with update and dismiss; once per session |
| 4 | Normal access | `installed ≥ recommended` | No prompt |

## Lifecycle

- Fetch on launch, before app content, without waiting on login, profile or product APIs.
- Block signed-out users, restored sessions, deep links, notification taps and Back alike.
- Recheck on resume, reconnect and return from the store. Keep refreshing while blocked, so a rollback restores access.
- Re-evaluate every state after each valid change; a dismissed prompt never suppresses a later forced update.

## When configuration fails

Bound the fetch with a timeout, fall back to the last valid configuration, and retry. With none, let the user in after the timeout. A product API failure alone never activates maintenance. Document the first-launch policy.

## Providers

Use the one the project already has, if it passes M4. Check its current docs before coding.

| Provider | How an open session gets a change |
|---|---|
| Firebase Remote Config | Real-time listener, foreground only; it skips the minimum fetch interval. Activate, then re-evaluate |
| PostHog, Mixpanel flags | Cached, no push: reload on launch, resume and reconnect, and poll during a session. Assignments follow the user's ID, so target everyone and test signed-out users and a sign-out |
| Another service | Its documented delivery, proven against M1 to M4 |

Document the expected delay and test it against the SDK's cache and rate limits. For R1, register the listener at app level, keep it alive on blocking screens, apply blocks and releases without navigation or restart, and hold new optional prompts until the next launch.

## Acceptance criteria for the story

In the build, each gets a failing test of its decision, lifecycle or fallback logic first. QA then runs each in staging on every supported platform; until that is recorded, or an end-to-end test covers it, the control is UNVERIFIED.

- [AC] M1 - turning maintenance on blocks signed-in and signed-out users, and Back, deep links and notifications cannot bypass it; turning it off restores access without a new build
- [AC] M2 - a version below the minimum is blocked and sent to the right store listing, stays blocked on return without updating, and gets in after updating or a rollback; a version at the minimum gets in
- [AC] M2 and M1 - with both on, forced update shows first, and lowering the minimum leaves maintenance showing
- [AC] M3 - a version between the thresholds gets one dismissible prompt per session; a version at or above the recommendation gets none
- [AC] M2 and M3 - changing one platform's thresholds leaves the other platform unchanged
- [AC] M4 - with the product's servers and sign-in down, all three controls can be published and reversed, on a fresh install and an existing session
- [AC] M4, outage - with the configuration service down, the app follows the documented fallback with and without cached values, and recovers on reconnect
- [AC] M4, refresh - a change and its rollback reach an open session within the documented delay, including while blocked
- [AC] Settings - malformed versions, and a recommended version below the minimum, are rejected
- [AC] R1 - an open session on a nested screen follows each change and rollback with no user action (leave this one out unless the project chose real-time delivery)

The story also gives the exact copy for each screen, the store links, the operator and the provider; ask for any it lacks.

## Accessibility baseline

Blocking screens take screen-reader focus and announce their title. Update, retry and dismiss are native, labelled controls.
