import { readFile } from "node:fs/promises";
import type { CallToolResult } from "@modelcontextprotocol/sdk/types.js";
import { text } from "./api.js";

// Refuse to inline anything larger; a full retina desktop is easily 10 MB,
// which is dead weight in the conversation.
const MAX_INLINE_BYTES = 4 << 20;

/** The app's reply with the picture it wrote attached: the scaled-down preview
 * where there is one, else the file itself. A reply without a path (an error,
 * or a capture opened in the editor) goes back as it is. */
export async function withImage(result: object): Promise<CallToolResult> {
  const { path, preview_path: preview } = result as { path?: string; preview_path?: string };
  if ("error" in result || !path) return text(result);
  const imagePath = preview ?? path;
  try {
    const data = await readFile(imagePath);
    if (data.byteLength > MAX_INLINE_BYTES) {
      return text({
        ...result,
        note: `image is ${Math.round(data.byteLength / 1024)} KB, too large to inline — read it from 'path' if needed`,
      });
    }
    return {
      content: [...text(result).content, { type: "image", data: data.toString("base64"), mimeType: "image/png" }],
    };
  } catch {
    return text({ ...result, warning: `saved but could not be read back from ${imagePath}` });
  }
}
