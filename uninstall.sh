#!/bin/bash
# Removes the island, the clones it patched, and its Claude Code hook.
set -euo pipefail
plugins=$HOME/.config/omarchy/plugins
id=rustyisacat.island

# Only clones carrying the island's patch are touched.
for m in "$plugins"/*/manifest.json; do
  [[ -f $m ]] || continue
  dir=$(dirname "$m")
  [[ $(jq -r '.omarchy.clonedFrom // empty' "$m") =~ ^omarchy\.(notifications|osd|lock)$ ]] || continue
  grep -rqE 'islandSender|LockIsland' "$dir" --include='*.qml' || continue
  omarchy plugin remove "$(basename "$dir")" --yes
done

settings=$HOME/.claude/settings.json
if [[ -f $settings ]]; then
  python3 - "$settings" "$plugins/$id/claude-hook" <<'PY'
import json, sys
path, hook = sys.argv[1:]
d = json.load(open(path))
hooks = d.get("hooks", {})
changed = False
for event in list(hooks):
    kept = []
    for entry in hooks[event]:
        rest = [h for h in entry.get("hooks", []) if h.get("command") != hook]
        changed |= len(rest) != len(entry.get("hooks", []))
        if rest:
            kept.append({**entry, "hooks": rest})
    hooks[event] = kept
    if not kept:
        del hooks[event]
if changed:
    json.dump(d, open(path, "w"), indent=2)
PY
fi

if [[ -d $plugins/$id ]]; then
  omarchy plugin remove "$id" --yes
fi
rm -f "$HOME"/.local/state/island-{shelf,launches,timer,settings}.json "$HOME"/.local/state/island-autoclear
omarchy restart shell
echo "Removed."
