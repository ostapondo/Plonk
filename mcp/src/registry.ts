// Where the tool files declare what Plonk can do. They register into whatever
// host they are handed, so the same declarations become either one MCP tool
// each or the functions code mode offers, and neither has a copy of its own.
import type { CallToolResult } from "@modelcontextprotocol/sdk/types.js";
import type { z } from "zod";

export interface ToolHost {
  tool<S extends z.ZodRawShape>(
    name: string,
    description: string,
    shape: S,
    handler: (args: z.infer<z.ZodObject<S>>) => Promise<CallToolResult>
  ): void;
}

export interface PlonkTool {
  name: string;
  description: string;
  shape: z.ZodRawShape;
  handler: (args: never) => Promise<CallToolResult>;
}

/** Runs every register function and keeps what it declared, in order. */
export function collect(registers: ((host: ToolHost) => void)[]): PlonkTool[] {
  const tools: PlonkTool[] = [];
  const host: ToolHost = {
    tool: (name, description, shape, handler) => void tools.push({ name, description, shape, handler }),
  };
  for (const register of registers) register(host);
  return tools;
}
