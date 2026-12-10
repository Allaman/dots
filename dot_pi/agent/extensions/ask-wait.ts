import type { ExtensionAPI } from "@earendil-works/pi-coding-agent";

const WAIT_INSTRUCTION = `
## Wait for User Confirmation

When you ask the user a question or present options (e.g. "Want me to X?", "Should I Y?", "Which approach?"), STOP. Do not proceed with any action until the user responds.

Specifically:
- After asking a yes/no question, end your message. Wait for the user's answer.
- After presenting options or tradeoffs, end your message. Wait for the user to choose.
- Do not ask and then immediately implement. That is not acceptable.
- If you're uncertain and need clarification, ask and stop. Do not guess and act.

The only exception is when the user has already given explicit permission (e.g. "yes", "go ahead", "do it", "swap it"). In that case, proceed.`;

export default function (pi: ExtensionAPI) {
  pi.on("before_agent_start", async (event, ctx) => {
    return {
      systemPrompt: event.systemPrompt + WAIT_INSTRUCTION,
    };
  });
}
