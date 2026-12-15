#!/usr/bin/env node
// Builds Keyboard/Resources/emoji.json from an unpacked emojibase-data package.
// Usage: node scripts/build-emoji.mjs <path-to-emojibase-data-package>
import { readFileSync, writeFileSync } from "node:fs";
import { join, dirname } from "node:path";
import { fileURLToPath } from "node:url";

const pkg = process.argv[2];
if (!pkg) {
  console.error("usage: build-emoji.mjs <emojibase-data package dir>");
  process.exit(1);
}

const read = (p) => JSON.parse(readFileSync(join(pkg, "en", p), "utf8"));
const data = read("data.json");
const slack = read("shortcodes/iamcal.json");
const github = read("shortcodes/github.json");

const COMPONENT_GROUP = 2;
const groupOrder = [0, 1, 3, 4, 5, 6, 7, 8, 9];
const groupNames = [
  "Smileys",
  "People",
  "Animals and nature",
  "Food and drink",
  "Travel and places",
  "Activities",
  "Objects",
  "Symbols",
  "Flags",
];

const codes = (hex) => {
  const out = new Set();
  for (const src of [slack[hex], github[hex]]) {
    if (!src) continue;
    for (const c of Array.isArray(src) ? src : [src]) out.add(c);
  }
  return [...out];
};

const emoji = data
  .filter((e) => e.group !== undefined && e.group !== COMPONENT_GROUP)
  .sort((a, b) => a.order - b.order)
  .map((e) => {
    const entry = {
      e: e.emoji,
      g: groupOrder.indexOf(e.group),
      v: e.version,
      n: e.label,
      s: codes(e.hexcode),
      k: e.tags ?? [],
    };
    const tones = (e.skins ?? []).filter((s) => typeof s.tone === "number").map((s) => s.emoji);
    if (tones.length === 5) entry.t = tones;
    return entry;
  });

const out = join(dirname(fileURLToPath(import.meta.url)), "..", "Keyboard", "Resources", "emoji.json");
writeFileSync(out, JSON.stringify({ groups: groupNames, emoji }));
console.log(`wrote ${emoji.length} emoji to ${out}`);
