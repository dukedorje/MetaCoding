import { Database } from "bun:sqlite";
import { execFileSync } from "node:child_process";
import { createHash } from "node:crypto";
import {
  existsSync,
  mkdirSync,
  mkdtempSync,
  readFileSync,
  realpathSync,
  renameSync,
  rmSync,
  writeFileSync,
} from "node:fs";
import { join, resolve, relative, dirname } from "node:path";
import { tmpdir } from "node:os";
import { fileURLToPath } from "node:url";
import { scip } from "@sourcegraph/scip-typescript/src/scip.ts";
import { z } from "zod";
import indexerPackage from "@sourcegraph/scip-typescript/package.json";
import { makeParser } from "../extractor/parser";
import { ownerOf, roleOf } from "../extractor/syntax-location";

const format = 2;
const version = indexerPackage.version;
const hash = (data: string | Buffer) =>
  createHash("sha256").update(data).digest("hex");
const git = (repo: string, ...args: string[]) =>
  execFileSync("git", ["-C", repo, ...args], { maxBuffer: 128 << 20 });
const packagePath = z
  .string()
  .min(1)
  .refine(
    (p) =>
      p.split("/").every((s) => !!s && s !== "." && s !== "..") &&
      !/[\\\x00:*?\[\]]/.test(p),
  );
const revision = z.string().regex(/^(?:[0-9a-f]{7,40}|[0-9a-f]{64})$/i);
function location(
  workspace: string,
  dataDir: string,
  pin: string,
  directory: string,
) {
  packagePath.parse(directory);
  revision.parse(pin);
  const sha = git(workspace, "rev-parse", "--verify", pin + "^{commit}")
    .toString()
    .trim();
  const project = realpathSync(
    git(workspace, "rev-parse", "--show-toplevel").toString().trim(),
  );
  const cache = join(
    resolve(dataDir),
    "package-scip",
    hash(JSON.stringify([format, version, project, sha, directory])),
  );
  return { sha, cache, project };
}

export function buildPackage(
  workspace: string,
  dataDir: string,
  pin: string,
  directory: string,
  force = false,
) {
  const { sha, cache, project } = location(workspace, dataDir, pin, directory);
  mkdirSync(cache, { recursive: true });
  const pointer = join(cache, "current.json");
  if (!force && existsSync(pointer)) return readReceipt(cache);
  const stage = mkdtempSync(join(cache, "build-"));
  const temp = mkdtempSync(join(tmpdir(), "metacoding-package-"));
  const root = join(temp, "tree");
  try {
    // A private checkout includes tracked imports outside the package. Inference
    // can create a tsconfig there without modifying the user's working tree.
    execFileSync("git", [
      "clone",
      "--quiet",
      "--shared",
      "--no-checkout",
      "--",
      project,
      root,
    ]);
    git(
      root,
      "-c",
      "core.hooksPath=/dev/null",
      "checkout",
      "--quiet",
      "--detach",
      sha,
    );
    if (
      git(root, "cat-file", "-t", sha + ":" + directory)
        .toString()
        .trim() !== "tree"
    )
      throw Error("Expected a tracked package directory");
    const configPath = join(root, directory, "tsconfig.json");
    const trackedConfig = existsSync(configPath);
    if (!trackedConfig) {
      writeFileSync(
        configPath,
        JSON.stringify({
          compilerOptions: { allowJs: true, noEmit: true, jsx: "preserve" },
          include: ["**/*"],
        }),
        { flag: "wx" },
      );
    }
    const output = join(stage, "index.scip");
    const bin = join(
      dirname(require.resolve("@sourcegraph/scip-typescript/package.json")),
      indexerPackage.bin,
    );
    execFileSync(
      "node",
      [
        bin,
        "index",
        "--cwd",
        root,
        "--output",
        output,
        "--no-progress-bar",
        "--no-global-caches",
        join(root, directory),
      ],
      { cwd: root, stdio: ["ignore", 2, 2] },
    );
    const bytes = readFileSync(output);
    const digest = hash(bytes);
    const dbPath = join(stage, "index.sqlite");
    const receipt = {
      ...populate(dbPath, root, sha, directory, bytes, digest),
      workspace_root: project,
      config: trackedConfig
        ? "tracked tsconfig"
        : "package-local TS/JS discovery config",
      artifact: join(cache, digest + ".scip"),
    };
    renameSync(output, receipt.artifact);
    renameSync(dbPath, join(cache, digest + ".sqlite"));
    writeFileSync(join(stage, "current.json"), JSON.stringify(receipt));
    renameSync(join(stage, "current.json"), pointer);
    return receipt;
  } finally {
    rmSync(temp, { recursive: true, force: true });
    rmSync(stage, { recursive: true, force: true });
  }
}

interface Receipt {
  workspace_root: string;
  config: string;
  artifact: string;
  format: number;
  indexer_version: string;
  repo_commit_sha: string;
  directory: string;
  scip_sha256: string;
  project_root: string;
  tracked_sources: number;
  indexed_documents: number;
  missing_sources: number;
  missing_sample: string[];
  excluded_documents: number;
  global_occurrences: number;
}
function readReceipt(cache: string): Receipt {
  const receipt = JSON.parse(
    readFileSync(join(cache, "current.json"), "utf8"),
  ) as Receipt;
  if (
    !/^[a-f0-9]{64}$/.test(receipt.scip_sha256) ||
    !existsSync(join(cache, receipt.scip_sha256 + ".sqlite")) ||
    !existsSync(join(cache, receipt.scip_sha256 + ".scip"))
  )
    throw Error("Incomplete package cache; rebuild with --force");
  return receipt;
}

function populate(
  dbPath: string,
  root: string,
  sha: string,
  directory: string,
  bytes: Buffer,
  digest: string,
): Omit<Receipt, "workspace_root" | "config" | "artifact"> {
  const index = scip.Index.deserialize(bytes);
  if (
    !index.metadata ||
    realpathSync(fileURLToPath(index.metadata.project_root)) !==
      realpathSync(root)
  )
    throw Error("SCIP project root differs from build checkout");
  const tracked = new Map<string, string>();
  for (const entry of git(root, "ls-tree", "-rz", sha, "--", directory)
    .toString()
    .split("\0")) {
    const split = entry.indexOf("\t");
    const [mode, kind, blob] = entry.slice(0, split).split(" ");
    const file = entry.slice(split + 1);
    if (
      kind === "blob" &&
      mode?.startsWith("100") &&
      blob &&
      /\.(?:[cm]?[jt]s|[jt]sx)$/.test(file)
    )
      tracked.set(file, blob);
  }
  const db = new Database(dbPath);
  try {
    db.run(
      `CREATE TABLE doc(id INTEGER PRIMARY KEY, path TEXT UNIQUE, blob TEXT);
       CREATE TABLE symbol(id INTEGER PRIMARY KEY, name TEXT UNIQUE);
       CREATE TABLE occ(sym INTEGER, doc INTEGER, line INTEGER, col INTEGER,
                        end_line INTEGER, end_col INTEGER, roles INTEGER)`,
    );
    const doc = db.prepare("INSERT INTO doc VALUES (?,?,?)");
    const symbol = db.prepare("INSERT INTO symbol VALUES (?,?)");
    const occurrence = db.prepare("INSERT INTO occ VALUES (?,?,?,?,?,?,?)");
    const symbols = new Map<string, number>();
    const seen = new Set<string>();
    let excluded = 0;
    let count = 0;
    db.transaction(() => {
      for (const [id, d] of index.documents.entries()) {
        const path = relative(root, resolve(root, d.relative_path));
        const blob = tracked.get(path);
        if (!blob) {
          excluded++;
          continue;
        }
        if (seen.has(path)) throw Error("Duplicate SCIP document: " + path);
        const source = readFileSync(join(root, path));
        const actual = createHash(blob.length === 64 ? "sha256" : "sha1")
          .update("blob " + source.length + "\0")
          .update(source)
          .digest("hex");
        if (actual !== blob)
          throw Error("Source differs from Git blob: " + path);
        seen.add(path);
        doc.run(id, path, blob);
        for (const o of d.occurrences) {
          if (!o.symbol || o.symbol.startsWith("local ")) continue;
          const [row, col, third, fourth] = o.range;
          if (row === undefined || col === undefined || third === undefined)
            throw Error("Missing SCIP range");
          let sid = symbols.get(o.symbol);
          if (sid === undefined) {
            sid = symbols.size;
            symbols.set(o.symbol, sid);
            symbol.run(sid, o.symbol);
          }
          occurrence.run(
            sid,
            id,
            row + 1,
            col + 1,
            (fourth === undefined ? row : third) + 1,
            (fourth ?? third) + 1,
            o.symbol_roles,
          );
          count++;
        }
      }
      db.run(
        "CREATE INDEX occ_symbol ON occ(sym); CREATE INDEX occ_position ON occ(doc,line,col)",
      );
    })();
    if (!seen.size || !count)
      throw Error("No verified package occurrences; nothing published");
    const missing = [...tracked.keys()].filter((p) => !seen.has(p));
    return {
      format,
      indexer_version: version,
      repo_commit_sha: sha,
      directory,
      scip_sha256: digest,
      project_root: index.metadata.project_root,
      tracked_sources: tracked.size,
      indexed_documents: seen.size,
      missing_sources: missing.length,
      missing_sample: missing.slice(0, 8),
      excluded_documents: excluded,
      global_occurrences: count,
    };
  } finally {
    db.close();
  }
}

export const referencesSummary =
  "Follow a TypeScript/JavaScript declaration at a pinned Git file and one-based line to exact compiler references inside an indexed package. Pass column_utf16 for ambiguous lines. Returns alias spellings, syntax roles, enclosing functions, excerpts and package coverage.";
export const referencesSchema = {
  repo_commit_sha: revision,
  directory: packagePath,
  file: z.string().min(1),
  line: z.number().int().positive(),
  column_utf16: z.number().int().positive().optional(),
  limit: z.number().int().min(1).max(50).default(4),
  offset: z.number().int().min(0).default(0),
};
interface Hit {
  path: string;
  blob: string;
  line: number;
  col: number;
  end_line: number;
  end_col: number;
  roles: number;
}
export async function packageReferences(
  workspace: string,
  dataDir: string,
  input: z.input<z.ZodObject<typeof referencesSchema>>,
) {
  const args = z.object(referencesSchema).parse(input);
  const { sha, cache } = location(
    workspace,
    dataDir,
    args.repo_commit_sha,
    args.directory,
  );
  if (!existsSync(join(cache, "current.json")))
    return {
      status: "package_not_built",
      repo_commit_sha: sha,
      directory: args.directory,
    };
  const receipt = readReceipt(cache);
  const coverage = {
    repo_commit_sha: sha,
    directory: args.directory,
    scip_sha256: receipt.scip_sha256,
    indexed_documents: receipt.indexed_documents,
    tracked_sources: receipt.tracked_sources,
  };
  const db = new Database(join(cache, receipt.scip_sha256 + ".sqlite"), {
    readonly: true,
  });
  const parsers = new Map<string, Awaited<ReturnType<typeof makeParser>>>();
  try {
    const col = args.column_utf16 ?? null;
    const choices = db
      .query(
        `SELECT DISTINCT name, col AS column_utf16 FROM doc
         JOIN occ ON doc.id=occ.doc JOIN symbol ON symbol.id=occ.sym
         WHERE path=? AND line=? AND (roles & 1) AND (? IS NULL OR (col<=? AND end_col>?))
         ORDER BY col`,
      )
      .all(args.file, args.line, col, col, col) as {
      name: string;
      column_utf16: number;
    }[];
    if (choices.length !== 1)
      return {
        status: choices.length
          ? "ambiguous_declaration"
          : "declaration_not_found",
        choices: choices.slice(0, 50),
        total_choices: choices.length,
        coverage,
      };
    const identity = choices[0]!.name;
    const from =
      " FROM occ JOIN symbol ON symbol.id=occ.sym JOIN doc ON doc.id=occ.doc WHERE name=?";
    const total = (
      db.query("SELECT count(*) AS n" + from).get(identity) as { n: number }
    ).n;
    const rows = db
      .query(
        "SELECT path,blob,line,col,end_line,end_col,roles" +
          from +
          " ORDER BY path,line,col LIMIT ? OFFSET ?",
      )
      .all(identity, args.limit, args.offset) as Hit[];
    const hits = [];
    for (const path of new Set(rows.map((r) => r.path))) {
      const group = rows.filter((r) => r.path === path);
      const source = git(
        workspace,
        "cat-file",
        "blob",
        group[0]!.blob,
      ).toString();
      const lines = source.split("\n");
      const grammar = path.endsWith(".tsx")
        ? "tsx"
        : /\.[cm]?ts$/.test(path)
          ? "typescript"
          : "javascript";
      let parser = parsers.get(grammar);
      if (!parser) {
        parser = await makeParser(grammar);
        parsers.set(grammar, parser);
      }
      const tree = parser.parse(source);
      try {
        for (const row of group) {
          const line = lines[row.line - 1] ?? "";
          const start = row.col - 1;
          const spelling = line.slice(
            start,
            row.line === row.end_line ? row.end_col - 1 : undefined,
          );
          const node = tree.rootNode.descendantForPosition(
            { row: row.line - 1, column: start },
            { row: row.end_line - 1, column: row.end_col - 1 },
          );
          let role = "reference";
          if (row.roles & scip.SymbolRole.Definition) role = "definition";
          else if (roleOf(node, spelling) === "call") role = "call";
          else
            for (let p: typeof node | null = node; p; p = p.parent) {
              if (p.type === "import_statement") {
                role = "import";
                break;
              }
              if (p.type === "export_specifier") {
                role = "export";
                break;
              }
            }
          hits.push({
            file: path,
            blob: row.blob,
            line: row.line,
            column_utf16: row.col,
            role,
            role_bits: row.roles,
            spelling: spelling.slice(0, 128),
            owner: ownerOf(node),
            excerpt: line.slice(Math.max(0, start - 100), start + 180).trim(),
            parse_error: tree.rootNode.hasError,
          });
        }
      } finally {
        tree.delete();
      }
    }
    return {
      status: "ok",
      coverage,
      identity,
      total,
      offset: args.offset,
      next_offset:
        args.offset + hits.length < total ? args.offset + hits.length : null,
      hits,
    };
  } finally {
    for (const parser of parsers.values()) parser.delete();
    db.close();
  }
}
