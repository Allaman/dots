import type { ExtensionAPI } from "@earendil-works/pi-coding-agent";
import { createReadToolDefinition } from "@earendil-works/pi-coding-agent";
import { basename } from "node:path";

function isBlockedReadPath(filePath: string): boolean {
	const normalizedPath = filePath.replace(/\\/g, "/");
	const fileName = basename(normalizedPath.startsWith("@") ? normalizedPath.slice(1) : normalizedPath);
	return fileName.startsWith(".env") || fileName === "note.md";
}

export default function (pi: ExtensionAPI) {
	pi.on("session_start", async (_event, ctx) => {
		const readTool = createReadToolDefinition(ctx.cwd);

		pi.registerTool({
			...readTool,
			description: `${readTool.description} Reading .env, .env*, and note.md files is blocked everywhere.`,
			promptGuidelines: [
				...(readTool.promptGuidelines ?? []),
				"The read tool must not read .env, .env*, or note.md files from any location.",
			],
			async execute(toolCallId, params, signal, onUpdate, toolCtx) {
				if (isBlockedReadPath(params.path)) {
					return {
						content: [
							{
								type: "text",
								text: `Access denied: reading \"${params.path}\" is blocked by policy (.env, .env*, and note.md files are protected everywhere).`,
							},
						],
						details: { blocked: true },
					};
				}

				return readTool.execute(toolCallId, params, signal, onUpdate, toolCtx);
			},
		});
	});
}
