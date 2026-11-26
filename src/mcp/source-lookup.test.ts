import { test, expect } from "bun:test";
import { execFileSync } from "node:child_process";
import { mkdtempSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { sourceLookup } from "./source-lookup";

test("pinned lookup distinguishes literal registrations, real calls and lexical noise", async () => {
  const repo = mkdtempSync(join(tmpdir(), "metacoding-lookup-"));
  const git = (...args: string[]) => execFileSync("git", ["-C", repo, ...args], { encoding: "utf8" }).trim();
  try {
    git("init", "-q");
    const path = join(repo, "a.ts");
    writeFileSync(path, [
      'const op = "contacts.receipts";',
      'function run() { /* 😀 send */ peer.send(); resend(); send(); }',
      '// send contacts.receipts',
    ].join("\n"));
    git("add", ".");
    git("-c", "user.name=test", "-c", "user.email=test@example.org", "commit", "-qm", "fixture");
    const sha = git("rev-parse", "HEAD");
    writeFileSync(path, "different();");
    const lookup = { repo_commit_sha: sha, term: "send", role: "call" as const };
    const all = await sourceLookup(repo, lookup);
    expect(all.hits.map(h => [h.line, h.column_utf16, h.owner?.name])).toEqual([[2, 37, "run"], [2, 55, "run"]]);
    expect(all.hits[0]?.blob).toBe(git("rev-parse", sha + ":a.ts"));
    expect(all.limited).toBe(false);
    expect((await sourceLookup(repo, { ...lookup, limit: 1 })).limited).toBe(true);
    expect((await sourceLookup(repo, { ...lookup, directory: "absent" })).hits).toEqual([]);
    expect((await sourceLookup(repo, { repo_commit_sha: sha, term: "contacts.receipts" })).hits.map(h => h.role)).toEqual(["string"]);
  } finally { rmSync(repo, { recursive: true, force: true }); }
});
