// Navigation against immutable Git objects when SCIP has no usable snapshot.
import { execFile } from "node:child_process";
import { promisify } from "node:util";
import type Parser from "web-tree-sitter";
import { z } from "zod";
import { makeParser } from "../extractor/parser";

const exec = promisify(execFile);
const maxFiles = 48;
const maxBlobBytes = 1024 * 1024;
export const lookupSummary = "Find exact TS/JS identifiers and simple quoted strings at a Git commit, including dotted operation names. Returns syntax roles, enclosing function ranges and blob IDs. Scope by directory for production or test leads. No graph build required. Dynamic dispatch and aliases require further tracing.";
export const lookupSchema = {
  term: z.string().min(1).max(256).regex(/^[^\r\n\0]+$/),
  repo_commit_sha: z.string().regex(/^(?:[a-f0-9]{7,40}|[a-f0-9]{64})$/i),
  role: z.enum(["call", "declaration", "identifier", "string"]).optional(),
  directory: z.string().regex(/^[\w.@/-]+$/).refine(s => !s.startsWith("/") && !s.split("/").includes("..")).optional(),
  limit: z.number().int().min(1).max(50).default(12),
};
const schema = z.object(lookupSchema);
const functionNodes = new Set([
  "function_declaration", "method_definition", "generator_function_declaration",
  "function_expression", "arrow_function", "generator_function",
]);
const identifierNodes = new Set([
  "identifier", "property_identifier", "type_identifier",
  "shorthand_property_identifier", "shorthand_property_identifier_pattern",
]);

function ownerOf(node: Parser.SyntaxNode) {
  for (let parent = node.parent; parent; parent = parent.parent) {
    if (!functionNodes.has(parent.type)) continue;
    const name = parent.childForFieldName("name") ?? parent.parent?.childForFieldName("name");
    return {
      name: name?.text.slice(0, 120) ?? null,
      lines: [parent.startPosition.row + 1, parent.endPosition.row + 1],
    };
  }
  return null;
}

function roleOf(node: Parser.SyntaxNode, term: string) {
  const parent = node.parent;
  if (parent?.type === "string" && node.text === term && parent.text.slice(1, -1) === term) return "string";
  if (!identifierNodes.has(node.type) || node.text !== term) return null;
  const isMember = parent?.type === "member_expression" && parent.childForFieldName("property")?.id === node.id;
  const callee = isMember ? parent : node;
  if (callee.parent?.type === "call_expression" && callee.parent.childForFieldName("function")?.id === callee.id) return "call";
  if (parent?.childForFieldName("name")?.id === node.id) {
    if (parent.type.includes("declaration") || ["variable_declarator", "method_definition"].includes(parent.type)) {
      return "declaration";
    }
  }
  return "identifier";
}

export async function sourceLookup(workspace: string, input: z.input<typeof schema>) {
  const { term, repo_commit_sha, directory, limit } = schema.parse(input);
  const git = async (...args: string[]) => (await exec("git", ["-C", workspace, ...args], { maxBuffer: 8 * 1024 * 1024 })).stdout;
  const sha = (await git("rev-parse", "--verify", repo_commit_sha + "^{commit}")).trim();
  const prefix = directory && directory !== "." ? directory.replace(/\/+$/, "") + "/" : "";
  const paths = ["ts", "tsx", "mts", "cts", "js", "jsx", "mjs", "cjs"].map(ext => ":(top,glob)" + prefix + "**/*." + ext);
  let names: string;
  try {
    names = await git("grep", "--full-name", "-IlzF", "-e", term, sha, "--", ...paths);
  } catch (error) {
    if ((error as {code?: number}).code !== 1) throw error;
    names = "";
  }
  const files = names.split("\0").filter(Boolean).map(name => name.slice(sha.length + 1));
  const parsers = new Map<string, Parser>();
  const hits = [];
  const skipped = [];
  const parseErrors = [];
  let inspected = 0;
  let limited = false;
  try {
    outer: for (const file of files) {
      if (inspected >= maxFiles) {
        limited = true;
        break;
      }
      inspected++;
      const blob = (await git("rev-parse", "--verify", sha + ":" + file)).trim();
      if (Number(await git("cat-file", "-s", blob)) > maxBlobBytes) {
        skipped.push(file);
        continue;
      }
      const source = await git("cat-file", "blob", blob);
      const grammar = file.endsWith(".tsx") ? "tsx" : /\.[cm]?ts$/.test(file) ? "typescript" : "javascript";
      let parser = parsers.get(grammar);
      if (!parser) {
        parser = await makeParser(grammar);
        parsers.set(grammar, parser);
      }
      const tree = parser.parse(source);
      try {
        const root = tree.rootNode;
        if (root.hasError) parseErrors.push(file);
        for (let i = source.indexOf(term); i >= 0; i = source.indexOf(term, i + term.length)) {
          const node = root.descendantForIndex(i, i + term.length);
          const role = roleOf(node, term);
          if (!role || (input.role && role !== input.role)) continue;
          if (hits.length === limit) {
            limited = true;
            break outer;
          }
          hits.push({
            file, blob, role, owner: ownerOf(node),
            line: node.startPosition.row + 1,
            column_utf16: node.startPosition.column + 1,
          });
        }
      } finally { tree.delete(); }
    }
  } finally { for (const parser of parsers.values()) parser.delete(); }
  return {
    repo_commit_sha: sha, directory: directory ?? ".", term,
    candidate_files: files.length, inspected_files: inspected, limited,
    skipped_oversize: skipped, parse_errors: parseErrors, hits,
  };
}
