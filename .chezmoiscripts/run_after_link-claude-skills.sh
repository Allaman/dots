#!/usr/bin/env bash
# pi reads ~/.agents/skills natively, Claude Code does not.
set -euo pipefail

src="$HOME/.agents/skills"
dst="$HOME/.claude/skills"
mkdir -p "$dst"

for skill in "$src"/*/; do
  skill="${skill%/}"
  ln -sfn "$skill" "$dst/$(basename "$skill")"
done

# remove links to skills that were deleted from ~/.agents/skills
find "$dst" -maxdepth 1 -type l ! -exec test -e {} \; -delete
