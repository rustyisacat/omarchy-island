#!/bin/bash
# Removes the island, the clones the installer made, and its Claude Code hook.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
. "$here/owned.sh"
id=rustyisacat.island

# Only what the installer recorded, and only if you have not changed it since.
for name in notifications osd lock; do
  # With a record, only the folder it names; without one, a candidate to check.
  if [[ -f $record/$name ]]; then dir=$(recorded "$name") || continue; else dir=$(clone_of "$name"); fi
  [[ -n $dir ]] || continue
  if [[ -f $record/$name ]]; then
    unchanged "$name" "$dir" || { echo "left $dir: you have edited it"; continue; }
  elif ! { build "$name" && same_as_built "$dir"; }; then
    echo "left $dir: the installer has no record of making it (omarchy plugin remove $(basename "$dir"))"
    continue
  fi
  omarchy plugin remove "$(basename "$dir")" --yes
  rm -f "$record/$name"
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
  # "plugin remove" deletes a git checkout outright, so keep any edits first.
  if [[ -d $plugins/$id/.git && -n $(git -C "$plugins/$id" status --porcelain) ]]; then
    saved=$(backup "$plugins/$id") || { echo "could not back up $id, so it was not removed" >&2; exit 1; }
    echo "you have changes in $id; copy kept in $saved"
  fi
  omarchy plugin remove "$id" --yes
fi
rm -f "$record/island"
rm -f "$HOME"/.local/state/island-{shelf,launches,timer,settings}.json "$HOME"/.local/state/island-autoclear
omarchy restart shell
echo "Removed."
