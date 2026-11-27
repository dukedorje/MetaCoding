import type Parser from "web-tree-sitter";

const functionNodes = new Set([
  "function_declaration", "method_definition", "generator_function_declaration",
  "function_expression", "arrow_function", "generator_function",
]);
const identifierNodes = new Set([
  "identifier", "property_identifier", "type_identifier",
  "shorthand_property_identifier", "shorthand_property_identifier_pattern",
]);

export function ownerOf(node: Parser.SyntaxNode) {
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

export function roleOf(node: Parser.SyntaxNode, term: string) {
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
