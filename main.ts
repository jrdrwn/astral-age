// Astral Age Sprint: One Minute of Star Magic — make.fun bounty entry.
// Hands in the sheet of stills from the pilot video: copies keyframes.jpg
// (made from video.mp4 with the exact commands RULES.txt gives) to
// /output/entry.png and prints that path.
// Node 22, standard library only, no network, deterministic.
import { copyFileSync, existsSync, mkdirSync, readFileSync, statSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

const here = dirname(fileURLToPath(new URL(import.meta.url)));
const out = process.env.MAKEFUN_OUTPUT_DIR ?? "/output";
const entry = join(out, "entry.png");

function handIn(): void {
  mkdirSync(out, { recursive: true });
  copyFileSync(join(here, "keyframes.jpg"), entry);
  console.log(entry);
}

// --verify: a local smoke test of the hand-in, without grading.
// Checks the sheet the entry hands in against the gate's caps.
function verify(): void {
  const problems: string[] = [];
  const sheet = join(here, "keyframes.jpg");
  if (!existsSync(sheet)) {
    problems.push("keyframes.jpg is missing");
  } else {
    const bytes = statSync(sheet).size;
    if (bytes > 1048576) problems.push(`keyframes.jpg is ${bytes} bytes (over 1 MiB)`);
    const head = readFileSync(sheet);
    if (head[0] !== 0xff || head[1] !== 0xd8) problems.push("keyframes.jpg is not a JPEG");
    // JPEG SOF0/SOF2 carries width and height; scan the markers for it.
    let w = 0;
    let h = 0;
    for (let i = 2; i + 8 < head.length; i++) {
      if (head[i] !== 0xff) continue;
      const marker = head[i + 1];
      if (marker === 0xc0 || marker === 0xc2) {
        h = (head[i + 5] << 8) | head[i + 6];
        w = (head[i + 7] << 8) | head[i + 8];
        break;
      }
    }
    if (w !== 1004 || h !== 886) problems.push(`keyframes.jpg is ${w}x${h} (want 1004x886)`);
  }
  const video = join(here, "video.mp4");
  if (!existsSync(video)) {
    problems.push("video.mp4 is missing");
  } else if (statSync(video).size > 104857600) {
    problems.push("video.mp4 is over 100 MiB");
  }
  if (problems.length > 0) {
    console.log(`FAIL: ${problems.join("; ")}`);
    process.exitCode = 1;
  } else {
    console.log("PASS: keyframes.jpg 1004x886 JPEG under 1 MiB, video.mp4 present under 100 MiB");
  }
}

if (process.argv.includes("--verify")) {
  verify();
} else {
  handIn();
}
