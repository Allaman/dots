import type { ExtensionAPI } from "@earendil-works/pi-coding-agent";

const DANGEROUS_GIT_PATTERNS: Array<{ pattern: RegExp; reason: string }> = [
  { pattern: /\bgit\s+(?:-[^;&|\n]+\s+)*reset\b/i, reason: "git reset is blocked" },
  { pattern: /\bgit\s+(?:-[^;&|\n]+\s+)*clean\b/i, reason: "git clean is blocked" },
  { pattern: /\bgit\s+(?:-[^;&|\n]+\s+)*rebase\b/i, reason: "git rebase is blocked" },
  { pattern: /\bgit\s+(?:-[^;&|\n]+\s+)*checkout\b/i, reason: "git checkout is blocked" },
  { pattern: /\bgit\s+(?:-[^;&|\n]+\s+)*switch\b/i, reason: "git switch is blocked" },
  { pattern: /\bgit\s+(?:-[^;&|\n]+\s+)*restore\b/i, reason: "git restore is blocked" },
  { pattern: /\bgit\s+(?:-[^;&|\n]+\s+)*rm\b/i, reason: "git rm is blocked" },
  { pattern: /\bgit\s+(?:-[^;&|\n]+\s+)*commit\b[^;&|\n]*\s--amend\b/i, reason: "git commit --amend is blocked" },
  { pattern: /\bgit\s+(?:-[^;&|\n]+\s+)*push\b[^;&|\n]*(?:--force(?:-with-lease|-if-includes)?\b|-f\b|--mirror\b|--delete\b|\s:[^\s;&|]+|\s\+[^\s;&|]+)/i, reason: "destructive git push is blocked" },
  { pattern: /\bgit\s+(?:-[^;&|\n]+\s+)*branch\b[^;&|\n]*\s-[dD]\b/i, reason: "git branch deletion is blocked" },
  { pattern: /\bgit\s+(?:-[^;&|\n]+\s+)*tag\b[^;&|\n]*\s-d\b/i, reason: "git tag deletion is blocked" },
  { pattern: /\bgit\s+(?:-[^;&|\n]+\s+)*stash\b\s+(?:pop|drop|clear)\b/i, reason: "destructive git stash operation is blocked" },
  { pattern: /\bgit\s+(?:-[^;&|\n]+\s+)*(?:filter-branch|filter-repo|update-ref|prune|replace)\b/i, reason: "history/ref rewrite operation is blocked" },
  { pattern: /\bgit\s+(?:-[^;&|\n]+\s+)*reflog\b\s+expire\b/i, reason: "git reflog expire is blocked" },
  { pattern: /\bgit\s+(?:-[^;&|\n]+\s+)*worktree\b\s+(?:remove|prune)\b/i, reason: "destructive git worktree operation is blocked" },
  { pattern: /\bgit\s+(?:-[^;&|\n]+\s+)*submodule\b\s+deinit\b/i, reason: "git submodule deinit is blocked" },
];

const GIT_WORKAROUND_PATTERNS: Array<{ pattern: RegExp; reason: string }> = [
  { pattern: /\b(?:python\d*(?:\.\d+)?|node|deno|bun|ruby|perl|php)\b[\s\S]*(?:\bgit\b|\.git\b)/i, reason: "interpreter-based git workaround is blocked" },
  { pattern: /\b(?:python\d*(?:\.\d+)?|node|deno|bun)\b[\s\S]*(?:subprocess|child_process|spawn\(|exec\(|execFile\()/i, reason: "interpreter-based command execution workaround is blocked" },
  { pattern: /\b(?:rm|mv|cp|chmod|chown|truncate|dd|install)\b[\s\S]*\.git\b/i, reason: "direct .git modification is blocked" },
  { pattern: /\.git\b[\s\S]*(?:>|>>|\btee\b|\bperl\b|\bsed\s+-i\b)/i, reason: "direct .git modification is blocked" },
];

const GIT_PATH_RE = /(?:^|[\\/])\.git(?:[\\/]|$)/;

type PiToolEvent = {
  toolName: string;
  input: Record<string, unknown>;
};

function inspectCommand(command: string): string | undefined {
  for (const { pattern, reason } of DANGEROUS_GIT_PATTERNS) {
    if (pattern.test(command)) return reason;
  }

  for (const { pattern, reason } of GIT_WORKAROUND_PATTERNS) {
    if (pattern.test(command)) return reason;
  }
}

function inspectPath(path: unknown): string | undefined {
  if (typeof path === "string" && GIT_PATH_RE.test(path)) {
    return "direct .git path access is blocked";
  }
}

function blockMessage(reason: string): string {
  return `${reason} by block-dangerous-git extension`;
}

export default function (pi: ExtensionAPI) {
  pi.on("tool_call", (event: PiToolEvent) => {
    if (event.toolName === "bash") {
      const command = event.input.command;
      if (typeof command === "string") {
        const reason = inspectCommand(command);
        if (reason) return { block: true, reason: blockMessage(reason) };
      }
    }

    if (event.toolName === "write" || event.toolName === "read" || event.toolName === "edit") {
      const reason = inspectPath(event.input.path);
      if (reason) return { block: true, reason: blockMessage(reason) };
    }
  });

  pi.on("user_bash", (event: { command: string }) => {
    const reason = inspectCommand(event.command);
    if (reason) {
      return {
        result: {
          output: blockMessage(reason),
          exitCode: 126,
          cancelled: false,
          truncated: false,
        },
      };
    }
  });

  pi.on("session_start", (_event, ctx) => {
    ctx.ui.setStatus("git-guard", "git guard: on");
  });
}
