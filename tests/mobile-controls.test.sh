#!/usr/bin/env bash
# Mobile release controls: scripts/mobile-controls.mjs driven over generated
# repos, plus the strings and paths implement, setup, ui and the PR share.
# The script prints one line per mobile app that needs attention and nothing
# otherwise, so silence is what a web-only or fully recorded repo must give.
set -uo pipefail
cd "$(dirname "$0")/.." || exit 2
export NODE_DISABLE_COLORS=1 FORCE_COLOR=0 NO_COLOR=1

failures=0
check() { # <name> <expected: ok|fail> <actual exit code>
  local name="$1" expected="$2" actual="$3"
  if { [[ "$expected" == ok && "$actual" -eq 0 ]] || [[ "$expected" == fail && "$actual" -ne 0 ]]; }; then
    echo "PASS: $name"
  else
    echo "FAIL: $name"
    failures=$((failures + 1))
  fi
}
expect_eq() { # <name> <expected> <actual>
  if [[ "$2" == "$3" ]]; then echo "PASS: $1"; else
    printf 'FAIL: %s\n  expected: %s\n  actual:   %s\n' "$1" "$2" "$3"; failures=$((failures + 1)); fi
}

DEV=plugins/raftkit-dev
SCRIPT=$DEV/scripts/mobile-controls.mjs
IMPL=$DEV/skills/implement
REF=$IMPL/references/mobile-controls.md
RECIPE=$DEV/skills/ui/references/recipe-mobile-release-controls.md
OLD=$DEV/skills/ui/references/recipe-in-app-auto-update.md
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT

put() { mkdir -p "$(dirname "$1")"; printf '%s\n' "$2" > "$1"; }
run() { node "$SCRIPT" --root "$1" 2>&1; echo "exit $?"; }
IOS_PROJ='IPHONEOS_DEPLOYMENT_TARGET = 16.0; productType = "com.apple.product-type.application";'
NEW='check needed: no record'

# --- detection ---
R=$T/expo; put "$R/package.json" '{"dependencies":{"expo":"~54.0.0","react-native":"0.81.0"}}'; put "$R/app.json" '{"expo":{"name":"x"}}'
expect_eq "MC1 a managed Expo app is found on both platforms" "mobile app: . (expo) ios, android — $NEW
exit 0" "$(run "$R")"
put "$R/app.json" '{"expo":{"platforms":["ios","web"]}}'
expect_eq "MC2 app.json platforms narrow an Expo app" "mobile app: . (expo) ios — $NEW
exit 0" "$(run "$R")"
put "$R/app.json" '{"expo":{"platforms":["web"]}}'
expect_eq "MC3 an Expo app that targets web only is not mobile" "exit 0" "$(run "$R")"

R=$T/rn; put "$R/package.json" '{"dependencies":{"react-native":"0.81.0"}}'
put "$R/ios/App.xcodeproj/project.pbxproj" "$IOS_PROJ"; put "$R/android/app/build.gradle" "apply plugin: 'com.android.application'"
expect_eq "MC4 a bare React Native app is one app, not three" "mobile app: . (react-native) ios, android — $NEW
exit 0" "$(run "$R")"

R=$T/flutter; put "$R/pubspec.yaml" $'name: x\ndependencies:\n  flutter:\n    sdk: flutter'; mkdir -p "$R/ios" "$R/android" "$R/web"
expect_eq "MC5 a Flutter app is found" "mobile app: . (flutter) ios, android — $NEW
exit 0" "$(run "$R")"
put "$R/pubspec.yaml" $'name: x\ndependencies:\n  flutter:\n    sdk: flutter\nflutter:\n  plugin:\n    platforms: {}'
expect_eq "MC6 a Flutter plugin package is not an app" "exit 0" "$(run "$R")"

R=$T/native; put "$R/ios/Shop.xcodeproj/project.pbxproj" "$IOS_PROJ"
put "$R/android/build.gradle.kts" 'plugins { id("com.android.application") version "8.7.0" apply false }'
put "$R/android/app/build.gradle.kts" 'plugins { alias(libs.plugins.android.application) }'
expect_eq "MC7 sibling native projects are one app on both platforms" "mobile app: . (native) ios, android — $NEW
exit 0" "$(run "$R")"
R=$T/nativeroot; put "$R/Shop.xcodeproj/project.pbxproj" "$IOS_PROJ"
expect_eq "MC8 an Xcode project at the root is found" "mobile app: . (native) ios — $NEW
exit 0" "$(run "$R")"
R=$T/notapp; put "$R/Kit.xcodeproj/project.pbxproj" 'IPHONEOS_DEPLOYMENT_TARGET = 16.0; productType = "com.apple.product-type.framework";'
put "$R/Mac.xcodeproj/project.pbxproj" 'MACOSX_DEPLOYMENT_TARGET = 14.0; productType = "com.apple.product-type.application";'
put "$R/lib/build.gradle" "apply plugin: 'com.android.library'"
expect_eq "MC9 frameworks, Mac apps and Android libraries are not mobile apps" "exit 0" "$(run "$R")"

R=$T/mono; put "$R/package.json" '{"workspaces":["apps/*"]}'; put "$R/apps/web/package.json" '{"dependencies":{"next":"16.0.0"}}'
put "$R/apps/driver/package.json" '{"dependencies":{"expo":"~54.0.0"}}'; put "$R/apps/driver/app.config.ts" 'export default {}'
put "$R/apps/rider/pubspec.yaml" $'dependencies:\n  flutter:\n    sdk: flutter'; mkdir -p "$R/apps/rider/android"
put "$R/packages/ui/package.json" '{"dependencies":{"expo":"~54.0.0"}}'
put "$R/node_modules/x/package.json" '{"dependencies":{"expo":"1"}}'; put "$R/node_modules/x/app.json" '{}'
expect_eq "MC10 a monorepo lists each app; web apps, shared packages and node_modules are skipped" "mobile app: apps/driver (expo) ios, android — $NEW
mobile app: apps/rider (flutter) android — $NEW
exit 0" "$(run "$R")"

R=$T/web; put "$R/package.json" '{"dependencies":{"next":"16.0.0","react-native-web":"0.20.0"}}'
expect_eq "MC11 a web-only repo prints nothing" "exit 0" "$(run "$R")"
expect_eq "MC12 a missing root is bad input" "missing or invalid --root
exit 2" "$(run "$T/none")"
R=$T/broken; put "$R/package.json" '{oops'; put "$R/ios/A.xcodeproj/project.pbxproj" "$IOS_PROJ"
expect_eq "MC13 an unreadable package.json does not hide a native app" "mobile app: . (native) ios — $NEW
exit 0" "$(run "$R")"

R=$T/kmp; put "$R/composeApp/build.gradle.kts" 'plugins { alias(libs.plugins.androidApplication) }'; put "$R/iosApp/iosApp.xcodeproj/project.pbxproj" "$IOS_PROJ"
expect_eq "MC33 one iOS and one Android module side by side are one app" "mobile app: . (native) ios, android — $NEW
exit 0" "$(run "$R")"
R=$T/logic; put "$R/build-logic/build.gradle.kts" 'gradlePlugin { plugins { register("a") { id = "acme.android.application" } } }'
put "$R/lib/build.gradle" $'// apply plugin: "com.android.application"\n/* id "com.android.application" */\napply plugin: "com.android.library"'
expect_eq "MC34 build logic and commented-out plugins are not apps" "exit 0" "$(run "$R")"
R=$T/xcodegen; put "$R/project.yml" $'targets:\n  Shop:\n    type: application\n    platform: iOS'
expect_eq "MC35 an XcodeGen app with no committed project is found" "mobile app: . (native) ios — $NEW
exit 0" "$(run "$R")"
R=$T/tuist; put "$R/Project.swift" 'let project = Project(targets: [.target(name: "Shop", destinations: .iOS, product: .app)])'
expect_eq "MC36 a Tuist app with no committed project is found" "mobile app: . (native) ios — $NEW
exit 0" "$(run "$R")"
R=$T/expocfg; put "$R/package.json" '{"dependencies":{"expo":"~54.0.0"}}'; put "$R/app.config.ts" 'export default { platforms: ["web"] }'
expect_eq "MC37 a web-only app.config is not mobile" "exit 0" "$(run "$R")"
put "$R/app.config.ts" 'export default { plugins: [["x", { platforms: ["ios"] }]] }'
expect_eq "MC38 a plugin's own platforms never narrow the app" "mobile app: . (expo) ios, android — $NEW
exit 0" "$(run "$R")"

# --- the record ---
R=$T/rec; put "$R/package.json" '{"dependencies":{"expo":"~54.0.0"}}'; put "$R/app.json" '{}'; put "$R/src/config.ts" 'x'
record() { # <js that edits `a`, the app entry>
  mkdir -p "$R/.raftkit"
  node -e '
    const p = (e) => ({ ios: { result: "PASS", evidence: e }, android: { result: "PASS", evidence: e } });
    const a = { path: ".", platforms: ["ios", "android"], operator: "PM", source: { provider: "Firebase Remote Config", files: ["src/config.ts"] },
      controls: { M1: p("e2e/m1.yaml"), M2: p("e2e/m2.yaml"), M3: p("e2e/m3.yaml"), M4: p("e2e/m4.yaml") } };
    eval(process.argv[1]);
    require("fs").writeFileSync(process.argv[2], JSON.stringify({ apps: [a] }));
  ' "$1" "$R/.raftkit/mobile-controls.json"
}
A='mobile app: . (expo) ios, android —'
record ''; expect_eq "MC14 M1 to M4 recorded PASS prints nothing, R1 absent" "exit 0" "$(run "$R")"
record 'a.controls.R1 = { ios: { result: "FAIL" }, android: { result: "FAIL" } }'
expect_eq "MC15 a failed R1 is never listed as missing" "exit 0" "$(run "$R")"
record 'a.controls.M1.ios = { result: "FAIL", evidence: "none in code" }; a.controls.M4.android = { result: "UNVERIFIED" }'
expect_eq "MC16 a recorded gap is listed per control and platform, with no new check" "$A recorded: M1 FAIL on ios, M4 UNVERIFIED on android
exit 0" "$(run "$R")"
record 'a.controls.M2.ios.evidence = " "'
expect_eq "MC17 PASS without evidence counts as UNVERIFIED" "$A recorded: M2 UNVERIFIED on ios
exit 0" "$(run "$R")"
record 'delete a.controls.M3'
expect_eq "MC18 a control the record leaves out counts as UNVERIFIED" "$A recorded: M3 UNVERIFIED on ios, M3 UNVERIFIED on android
exit 0" "$(run "$R")"
record 'a.source.files = ["src/gone.ts"]'
expect_eq "MC19 a configuration source that is gone reopens the check" "$A check needed: src/gone.ts is gone
exit 0" "$(run "$R")"
record 'a.source.files = []'
expect_eq "MC20 all PASS with no configuration source named reopens the check" "$A check needed: no configuration source recorded
exit 0" "$(run "$R")"
record 'a.path = "apps/other"'
expect_eq "MC21 an app the record does not name needs a check" "$A $NEW
exit 0" "$(run "$R")"
record 'a.controls = null; a.source = null'
expect_eq "MC22 a hollow entry is reported, not a crash" "$A recorded: M1 UNVERIFIED on ios, M1 UNVERIFIED on android, M2 UNVERIFIED on ios, M2 UNVERIFIED on android, M3 UNVERIFIED on ios, M3 UNVERIFIED on android, M4 UNVERIFIED on ios, M4 UNVERIFIED on android
exit 0" "$(run "$R")"
put "$R/.raftkit/mobile-controls.json" '{oops'
expect_eq "MC23 an unreadable record needs a check" "$A check needed: record unreadable
exit 0" "$(run "$R")"

# --- the contracts between files ---
# has <file> <string>...: every string is in the file, whatever its line wrapping
has() { local f="$1" flat s bad=0; shift; flat="$(tr '\n' ' ' < "$f" 2>/dev/null | tr -s ' ')"
  for s in "$@"; do [[ "$flat" == *"$s"* ]] || { echo "  not in $f: $s"; bad=1; }; done; return $bad; }
RUN='node ${CLAUDE_PLUGIN_ROOT}/scripts/mobile-controls.mjs --root'
grep -m1 '^1\. \*\*Intake' "$IMPL/SKILL.md" | grep -qF "$RUN" && has "$IMPL/SKILL.md" '`references/mobile-controls.md`'
check "MC24 implement runs the check at intake and names its reference" ok $?
has "$DEV/skills/setup/SKILL.md" "$RUN" 'implement/references/mobile-controls.md'
check "MC25 setup runs the same check" ok $?
has "$REF" 'Mobile controls missing on <platforms>: <list>. Every mobile app needs these before release. A story for them is drafted below.' \
  'Mobile controls: M<n> UNVERIFIED on <platform> — <what could not be read>. Name the configuration source, or approve the drafted story.' \
  'Mobile controls: M1–M4 PASS on <platforms>. R1: <present or not implemented>.'
check "MC26 the reference carries the story's three exact lines" ok $?
has "$REF" '`.raftkit/mobile-controls.json`' 'ui/references/recipe-mobile-release-controls.md' 'main backend' && has "$DEV/skills/ui/SKILL.md" 'references/recipe-mobile-release-controls.md'
check "MC27 the record path, the recipe and the M4 rule are named; ui routes to the recipe" ok $?
has "$IMPL/references/pr.md" 'M1 to M4 per platform' && has "$DEV/skills/scope-guard/SKILL.md" '.raftkit/mobile-controls.json'
check "MC28 the PR lists the controls; scope-guard exempts the record" ok $?
grep -m1 '^7\. \*\*On go' "$IMPL/SKILL.md" | grep -qF 'controls story'
check "MC39 implement creates the drafted controls story on go" ok $?
order="$(grep -oE '^\| [1-4] \| (Forced update|Maintenance|Optional update|Normal access)' "$RECIPE" 2>/dev/null | sed 's/.*| //' | paste -sd, -)"
expect_eq "MC29 the recipe's access order" "Forced update,Maintenance,Optional update,Normal access" "$order"
acs="$(grep -oE '^- \[AC\] M[1-4]' "$RECIPE" 2>/dev/null | grep -oE 'M[1-4]' | sort -u | paste -sd, -)"
expect_eq "MC30 the recipe carries criteria for all four mandatory controls" "M1,M2,M3,M4" "$acs"
grep -qiE 'expo|mobile variant|store listing' "$OLD"
check "MC31 the auto-update recipe no longer covers mobile" fail $?
has "$OLD" '### Web variant (React / Next.js)' 'version endpoint' 'recipe-mobile-release-controls.md'
check "MC32 the auto-update recipe keeps its web behaviour and points mobile on" ok $?

echo
echo "mobile-controls: $failures failure(s)"
[[ "$failures" -eq 0 ]]
