#!/bin/bash
# Installs the island. Options: --with-lock (lock screen), --with-claude (Claude Code status).
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
plugins=$HOME/.config/omarchy/plugins
id=rustyisacat.island
lock=0 claude=0
for arg in "$@"; do
  case $arg in
    --with-lock) lock=1 ;;
    --with-claude) claude=1 ;;
    *) echo "usage: $0 [--with-lock] [--with-claude]" >&2; exit 1 ;;
  esac
done

mkdir -p "$plugins/$id"
cp "$here"/plugin/* "$plugins/$id/"
chmod +x "$plugins/$id/claude-hook"
omarchy plugin validate "$plugins/$id"
omarchy-shell shell rescanPlugins >/dev/null
omarchy bar put $id --section center

clone_of() {
  local m
  for m in "$plugins"/*/manifest.json; do
    [[ $(jq -r '.omarchy.clonedFrom // empty' "$m") == "omarchy.$1" ]] && { dirname "$m"; return; }
  done
}

# Clone a built-in plugin and patch the copy. A clone you already have is left alone.
redirect() {
  local name=$1 dir
  if [[ -n $(clone_of "$name") ]]; then
    echo "skipped $name: you already have a clone of it (see patches/$name.patch)"
    return 1
  fi
  if ! patch --dry-run -s -d "${OMARCHY_PATH:-/usr/share/omarchy}/shell/plugins/$name" -p1 < "$here/patches/$name.patch" >/dev/null; then
    echo "skipped $name: your Omarchy version differs too much for the patch"
    return 1
  fi
  omarchy plugin clone "omarchy.$name"
  dir=$(clone_of "$name")
  patch -s -d "$dir" -p1 < "$here/patches/$name.patch"
}

redirect notifications || true
redirect osd || true
if ((lock)) && redirect lock; then
  cp "$here/lock/LockIsland.qml" "$(clone_of lock)/"
fi

if ((claude)); then
  python3 - "$plugins/$id/claude-hook" <<'PY'
import json, os, shutil, sys
p = os.path.expanduser("~/.claude/settings.json")
os.makedirs(os.path.dirname(p), exist_ok=True)
d = {}
if os.path.exists(p):
    shutil.copy(p, p + ".before-island")
    d = json.load(open(p))
for event in ["UserPromptSubmit", "PostToolUse", "Notification", "Stop", "SessionEnd"]:
    entries = d.setdefault("hooks", {}).setdefault(event, [])
    if not any(h.get("command") == sys.argv[1] for e in entries for h in e.get("hooks", [])):
        entries.append({"hooks": [{"type": "command", "command": sys.argv[1], "timeout": 5, "async": True}]})
json.dump(d, open(p, "w"), indent=2)
PY
fi

omarchy restart shell
echo
echo "Done. For search on SUPER+D, add this to ~/.config/hypr/bindings.lua:"
echo '  o.bind("SUPER + D", "Island search", "omarchy-shell island search")'
((lock)) && echo "Check the lock screen with: omarchy-shell lock preview   (then: omarchy-shell lock hidePreview)"
true
