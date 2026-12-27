// Turns the zod schemas the tools already have into the TypeScript a model
// reads. Generated, so a parameter cannot be described one way and checked
// another.
import { z } from "zod";
import type { PlonkTool } from "../registry.js";
import { RETURNS } from "./returns.js";

interface Schema {
  type?: string | string[];
  description?: string;
  enum?: unknown[];
  const?: unknown;
  anyOf?: Schema[];
  properties?: Record<string, Schema>;
  required?: string[];
  items?: Schema;
  default?: unknown;
}

/** Shapes that come up often enough to be worth a name. */
export const SHARED = "type Point = {x: number, y: number}; type Frame = {x: number, y: number, w: number, h: number}";

const alias = (keys: string): string | undefined => ({ "x,y": "Point", "x,y,w,h": "Frame" })[keys];

function typeOf(schema: Schema, notes: boolean): string {
  if (schema.enum) return schema.enum.map((value) => JSON.stringify(value)).join(" | ");
  if (schema.const !== undefined) return JSON.stringify(schema.const);
  if (schema.anyOf) return schema.anyOf.map((option) => typeOf(option, notes)).join(" | ");
  if (Array.isArray(schema.type)) return schema.type.map((type) => typeOf({ type }, notes)).join(" | ");
  if (schema.type === "array") {
    const item = typeOf(schema.items ?? {}, notes);
    return item.includes(" | ") && !item.startsWith("{") ? `(${item})[]` : `${item}[]`;
  }
  if (schema.type === "object") return objectOf(schema, notes);
  return schema.type === "integer" ? "number" : (schema.type ?? "unknown");
}

function objectOf(schema: Schema, notes: boolean): string {
  const entries = Object.entries(schema.properties ?? {});
  const named = alias(entries.map(([key]) => key).join(","));
  if (named) return named;
  const required = new Set(schema.required);
  const fields = entries.map(([key, value]) => {
    const note = notes && value.description ? ` /* ${value.description.replaceAll("*/", "* /")} */` : "";
    const fallback = value.default === undefined ? "" : ` = ${JSON.stringify(value.default)}`;
    return `${key}${required.has(key) ? "" : "?"}: ${typeOf(value, notes)}${fallback}${note}`;
  });
  return `{${fields.join(", ")}}`;
}

/** `name(args): result`, with what each parameter means when `notes` is on. */
export function signature(tool: PlonkTool, notes = false): string {
  const schema = z.toJSONSchema(z.object(tool.shape), { io: "input" }) as Schema;
  const args = Object.keys(tool.shape).length === 0 ? "" : objectOf(schema, notes);
  const optional = args !== "" && !schema.required?.length ? "?" : "";
  const parameters = args === "" ? "" : `args${optional}: ${args}`;
  return `${tool.name}(${parameters})${notes ? `: Promise<${RETURNS[tool.name]}>` : ""}`;
}
