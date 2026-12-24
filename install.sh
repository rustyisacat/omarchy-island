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

for need in jq python3 patch pactl fuser wl-copy gio fd; do
  command -v $need >/dev/null || { echo "missing required command: $need" >&2; exit 1; }
done

mkdir -p "$plugins/$id"
# After "omarchy plugin add" this script runs from the installed folder itself.
if [[ ! $here -ef $plugins/$id ]]; then
  cp "$here"/{*.qml,*.js,*.py,claude-hook,manifest.json} "$plugins/$id/"
fi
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

# Clone a built-in plugin and patch the copy. A clone you already have is left
# alone, and a patch that fails takes its clone with it. Callers test the result,
# which turns `set -e` off in here, so every step is checked by hand.
redirect() {
  local name=$1 dir source=${OMARCHY_PATH:-/usr/share/omarchy}/shell/plugins/$1
  dir=$(clone_of "$name")
  if [[ -n $dir ]]; then
    if ! grep -rqE 'islandSender|LockIsland' "$dir" --include='*.qml'; then
      echo "skipped $name: you already have your own clone of it (see patches/$name.patch)"
      return 1
    fi
    # The patch backs out cleanly only if the clone carries this version of it.
    patch -R --dry-run -s -f -d "$dir" -p1 < "$here/patches/$name.patch" >/dev/null 2>&1 && { echo "$name is already patched"; return 0; }
    local saved=$HOME/.local/state/island-old-$name
    rm -rf "$saved" && cp -r "$dir" "$saved" || return 1
    echo "updating $name (your old copy is in $saved)"
    omarchy plugin remove "$(basename "$dir")" --yes || return 1
  fi
  if ! patch --dry-run -s -d "$source" -p1 < "$here/patches/$name.patch" >/dev/null; then
    echo "skipped $name: your Omarchy version differs too much for the patch"
    return 1
  fi
  omarchy plugin clone "omarchy.$name" || return 1
  dir=$(clone_of "$name")
  [[ -n $dir ]] || return 1
  if ! patch -s -d "$dir" -p1 < "$here/patches/$name.patch"; then
    echo "skipped $name: the patch failed, removing the clone"
    omarchy plugin remove "$(basename "$dir")" --yes
    return 1
  fi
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
    if not os.path.exists(p + ".before-island"):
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
