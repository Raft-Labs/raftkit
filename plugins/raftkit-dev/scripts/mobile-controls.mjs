#!/usr/bin/env node
// Finds the iOS and Android apps in a repository and reads the committed record
// of their release controls (M1 maintenance mode, M2 forced update, M3 optional
// update, M4 independent configuration). Pure reader: judging a control and
// writing the record belong to implement/references/mobile-controls.md.
//
// One line per app that needs attention, nothing when none does:
//   mobile app: <path> (<framework>) <platforms> — check needed: <reason>
//   mobile app: <path> (<framework>) <platforms> — recorded: M1 FAIL on ios, …
// R1 (real-time delivery) is recommended only, so it is never listed.
//
// Usage: node mobile-controls.mjs --root <repo-root>
// Exit codes: 0 read · 2 bad input.
import { existsSync, readFileSync, readdirSync } from "node:fs";
import path from "node:path";

const args = process.argv.slice(2);
const at = args.indexOf("--root");
const root = at >= 0 ? args[at + 1] : undefined;
if (!root || !existsSync(root)) { console.error("missing or invalid --root"); process.exit(2); }

const PLATFORMS = ["ios", "android"];
const MANDATORY = ["M1", "M2", "M3", "M4"];
const SKIP = new Set(["node_modules", "Pods", "build", "dist", "vendor", "example", "examples", "build-logic", "buildSrc"]);
const MAX_DEPTH = 6;

const read = (p) => { try { return readFileSync(p, "utf8"); } catch { return ""; } };
const parse = (text) => { try { return JSON.parse(text); } catch { return null; } };
const list = (dir) => { try { return readdirSync(dir, { withFileTypes: true }); } catch { return []; } };

/** The cross-platform app whose project root is this directory, or null. */
function crossPlatformApp(dir, dirs, files) {
  const folders = PLATFORMS.filter((p) => dirs.includes(p));
  const deps = parse(read(path.join(dir, "package.json")))?.dependencies ?? {};
  if (deps.expo && files.some((f) => /^app\.(json|config\.[cm]?[jt]s)$/.test(f))) {
    const declared = parse(read(path.join(dir, "app.json")))?.expo?.platforms;
    if (Array.isArray(declared)) return { framework: "expo", platforms: PLATFORMS.filter((p) => declared.includes(p)) };
    // A config script is not run. Its plugins carry `platforms` too, so it only
    // rules mobile out when no list in it names a mobile platform.
    const lists = files.filter((f) => f.startsWith("app.config.")).flatMap((f) => read(path.join(dir, f)).match(/platforms:\s*\[[^\]]*\]/g) ?? []);
    return { framework: "expo", platforms: lists.length && !lists.some((l) => /ios|android/.test(l)) ? [] : PLATFORMS };
  }
  if (deps["react-native"] && folders.length) return { framework: "react-native", platforms: folders };
  const pubspec = read(path.join(dir, "pubspec.yaml"));
  if (/sdk:\s*flutter/.test(pubspec)) return { framework: "flutter", platforms: /^\s+plugin:/m.test(pubspec) ? [] : folders };
  return null;
}

function nativePlatforms(dir, dirs, files) {
  const xcode = dirs.filter((d) => d.endsWith(".xcodeproj")).map((d) => read(path.join(dir, d, "project.pbxproj")));
  const gradle = files.filter((f) => /^build\.gradle(\.kts)?$/.test(f)).flatMap((f) => read(path.join(dir, f)).replace(/\/\*[\s\S]*?\*\//g, "").replace(/\/\/.*$/gm, "").split("\n"));
  const xcodegen = read(path.join(dir, "project.yml"));
  const tuist = read(path.join(dir, "Project.swift"));
  const ios = xcode.some((t) => t.includes("IPHONEOS_DEPLOYMENT_TARGET") && /com\.apple\.product-type\.application["';]/.test(t))
    || (/type:\s*application\b/.test(xcodegen) && /\biOS\b/.test(xcodegen))
    || (/product:\s*\.app\b/.test(tuist) && /\biOS\b|\biPhone\b/.test(tuist));
  const android = gradle.some((l) => /android\.?application\b/i.test(l) && /plugin|\bid\b|alias/.test(l) && !/apply\s*\(?\s*false/.test(l));
  return PLATFORMS.filter((p) => (p === "ios" ? ios : android));
}

const apps = new Map();
const add = (dir, framework, platforms) => {
  if (!platforms.length) return;
  const seen = apps.get(dir)?.platforms ?? [];
  apps.set(dir, { path: dir, framework, platforms: PLATFORMS.filter((p) => seen.includes(p) || platforms.includes(p)) });
};

function walk(rel, depth) {
  const dir = path.join(root, rel);
  const entries = list(dir);
  const dirs = entries.filter((e) => e.isDirectory()).map((e) => e.name);
  const files = entries.filter((e) => e.isFile()).map((e) => e.name);
  const app = crossPlatformApp(dir, dirs, files);
  if (app) add(rel, app.framework, app.platforms);
  else {
    // ios/ and android/ under one folder are one app, named by that folder.
    const parts = rel.split("/");
    const cut = parts.findIndex((p) => PLATFORMS.includes(p.toLowerCase()));
    add(cut < 0 ? rel : parts.slice(0, cut).join("/") || ".", "native", nativePlatforms(dir, dirs, files));
  }
  if (depth >= MAX_DEPTH) return;
  for (const d of dirs) {
    // An app's own platform folders are part of it, not further apps.
    if (SKIP.has(d) || d.startsWith(".") || d.endsWith(".xcodeproj") || (app && PLATFORMS.includes(d))) continue;
    walk(rel === "." ? d : `${rel}/${d}`, depth + 1);
  }
}
walk(".", 0);

// One iOS-only and one Android-only native module in the same folder (Kotlin
// Multiplatform's composeApp and iosApp) are one app, named by that folder.
const siblings = new Map();
for (const a of apps.values()) {
  if (a.framework !== "native" || a.platforms.length > 1 || a.path === ".") continue;
  const parent = path.posix.dirname(a.path);
  siblings.set(parent, [...(siblings.get(parent) ?? []), a]);
}
for (const [parent, pair] of siblings) {
  if (pair.length !== 2 || pair[0].platforms[0] === pair[1].platforms[0] || apps.has(parent)) continue;
  for (const a of pair) apps.delete(a.path);
  add(parent, "native", PLATFORMS);
}

const recordPath = path.join(root, ".raftkit/mobile-controls.json");
const record = existsSync(recordPath) ? parse(read(recordPath)) : { apps: [] };

function attention(app) {
  if (!Array.isArray(record?.apps)) return "check needed: record unreadable";
  const entry = record.apps.find((a) => a?.path === app.path);
  if (!entry) return "check needed: no record";
  const source = Array.isArray(entry.source?.files) ? entry.source.files : [];
  const gone = source.find((f) => !existsSync(path.join(root, String(f))));
  if (gone) return `check needed: ${gone} is gone`;
  const gaps = [];
  for (const m of MANDATORY) for (const p of app.platforms) {
    const got = entry.controls?.[m]?.[p];
    const proven = got?.result === "PASS" && String(got.evidence ?? "").trim();
    if (!proven) gaps.push(`${m} ${got?.result === "FAIL" ? "FAIL" : "UNVERIFIED"} on ${p}`);
  }
  if (gaps.length) return `recorded: ${gaps.join(", ")}`;
  return source.length ? null : "check needed: no configuration source recorded";
}

for (const app of [...apps.values()].sort((a, b) => a.path.localeCompare(b.path))) {
  const note = attention(app);
  if (note) console.log(`mobile app: ${app.path} (${app.framework}) ${app.platforms.join(", ")} — ${note}`);
}
