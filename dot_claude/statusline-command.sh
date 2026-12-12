#!/bin/bash

input=$(cat)

model=$(echo "$input" | jq -r '.model.display_name')
used=$(echo "$input" | jq -r '.context_window.used_percentage // empty')

bar_width=10
if [ -n "$used" ]; then
  filled=$(printf '%.0f' "$(echo "$used * $bar_width / 100" | bc -l)")
  [ "$filled" -gt "$bar_width" ] && filled=$bar_width
  empty=$((bar_width - filled))
  bar=$(printf '%*s' "$filled" '' | tr ' ' '#')
  bar+=$(printf '%*s' "$empty" '' | tr ' ' '-')
  printf '\033[2m%s [%s] %.0f%%\033[0m' "$model" "$bar" "$used"
else
  printf '\033[2m%s\033[0m' "$model"
fi
