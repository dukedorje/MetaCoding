import { test, expect } from "bun:test";
import { execFileSync } from "node:child_process";
import { mkdtempSync, mkdirSync, rmSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { tmpdir } from "node:os";
import { buildPackage, packageReferences } from "./package-index";

test("pinned package index follows the compiler identity through an alias and reports actual coverage", async () => {
  const base = mkdtempSync(join(tmpdir(), "package-references-test-"));
  const repo = join(base, "repo");
  const data = join(base, "cache");
  mkdirSync(join(repo, "pkg"), { recursive: true });
  const git = (...args: string[]) =>
    execFileSync("git", ["-C", repo, ...args], { encoding: "utf8" }).trim();
  try {
    git("init", "-q");
    writeFileSync(
      join(repo, "pkg/tsconfig.json"),
      JSON.stringify({ include: ["*.ts"] }),
    );
    writeFileSync(
      join(repo, "pkg/math.ts"),
      "export function sum(x: number) { return x; }\n",
    );
    writeFileSync(
      join(repo, "pkg/other.ts"),
      "export function sum() { return 42; }\n",
    );
    writeFileSync(
      join(repo, "pkg/use.ts"),
      'import { sum as add } from "./math";\nexport function run() { /* 🦋 */ return add(2); }\n',
    );
    writeFileSync(join(repo, "pkg/absent.js"), "export const absent = 0;\n");
    git("add", ".");
    git(
      "-c",
      "user.name=test",
      "-c",
      "user.email=test@example.org",
      "commit",
      "-qm",
      "fixture",
    );
    const sha = git("rev-parse", "HEAD");
    const args = {
      repo_commit_sha: sha,
      directory: "pkg",
      file: "pkg/math.ts",
      line: 1,
      column_utf16: 18,
    };
    expect((await packageReferences(repo, data, args)).status).toBe(
      "package_not_built",
    );
    writeFileSync(join(repo, "pkg/math.ts"), "dirty file\n");
    const receipt = buildPackage(repo, data, sha, "pkg");
    expect(receipt.missing_sample).toEqual(["pkg/absent.js"]);
    expect(buildPackage(repo, data, sha, "pkg")).toEqual(receipt);
    const result = await packageReferences(repo, data, args);
    expect(result.status).toBe("ok");
    if (result.status !== "ok" || !result.hits) throw Error("lookup failed");
    expect(
      result.hits.some(
        (h) =>
          h.role === "call" && h.spelling === "add" && h.owner?.name === "run",
      ),
    ).toBe(true);
    expect(result.hits.some((h) => h.file === "pkg/other.ts")).toBe(false);
    expect(result.hits.find((h) => h.role === "definition")?.excerpt).toContain(
      "function sum",
    );
    const page = await packageReferences(repo, data, { ...args, limit: 1 });
    expect(page.next_offset).toBe(1);
    expect(
      (await packageReferences(repo, data, { ...args, line: 2 })).status,
    ).toBe("declaration_not_found");
  } finally {
    rmSync(base, { recursive: true, force: true });
  }
});
