#!/bin/bash
# Installs the island. Options: --with-lock (lock screen), --with-claude (Claude Code status).
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
. "$here/owned.sh"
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

# The island itself. After "omarchy plugin add" this script runs from the
# installed folder, and there is nothing to copy.
target=$plugins/$id
if [[ $here -ef $target ]]; then
  omarchy plugin validate "$target"
else
  new_stage
  cp "$here"/{*.qml,*.js,*.py,claude-hook,manifest.json} "$stage/"
  cp -r "$here/fish" "$stage/"
  chmod +x "$stage/claude-hook"
  omarchy plugin validate "$stage"
  if [[ -e $target || -L $target ]]; then
    # Unless it is exactly what was installed last time, keep a copy of it.
    if ! { [[ $(recorded island) == "$target" ]] && unchanged island "$target"; } &&
       ! { [[ ! -L $target ]] && [[ $(fingerprint "$stage") == "$(fingerprint "$target")" ]]; }; then
      saved=$(backup "$target") || { echo "could not back up $target, so nothing was changed" >&2; exit 1; }
      echo "your current $id differs from what was installed; copy kept in $saved"
    fi
    swap "$stage" "$target"
  else
    mv "$stage" "$target"
  fi
  remember island "$target"
fi
omarchy-shell shell rescanPlugins >/dev/null
omarchy bar put $id --section center

# Clone a built-in plugin and patch the copy. The replacement is built and
# checked first. A clone this installer did not make, or one you have edited, is
# left alone. Callers test the result, which turns `set -e` off in here, so every
# step is checked by hand.
redirect() {
  local name=$1 dir saved
  if ! build "$name"; then
    echo "skipped $name: your Omarchy version differs too much for the patch (nothing was changed)"
    return 1
  fi
  dir=$(recorded "$name")
  if [[ -n $dir ]]; then
    if ! unchanged "$name" "$dir"; then
      echo "skipped $name: you have edited $dir, so it is left as it is (see patches/$name.patch)"
      return 1
    fi
    same_as_built "$dir" && { echo "$name is up to date"; return 0; }
    cp "$dir/manifest.json" "$stage/manifest.json" && omarchy plugin validate "$stage" || return 1
    saved=$(backup "$dir") || return 1
    swap "$stage" "$dir" || return 1
    remember "$name" "$dir"
    echo "updated $name (your old copy is in $saved)"
    return 0
  fi
  dir=$(clone_of "$name")
  if [[ -n $dir ]]; then
    # Made before there was a record: ours only if it is byte for byte the same.
    same_as_built "$dir" && { remember "$name" "$dir"; echo "$name is already patched"; return 0; }
    echo "skipped $name: $dir was not made by this version of the installer, so it is left as it is"
    return 1
  fi
  omarchy plugin clone "omarchy.$name" || return 1
  dir=$(clone_of "$name")
  [[ -n $dir ]] || return 1
  rm "$stage/manifest.json" && cp -a "$stage/." "$dir/" || { omarchy plugin remove "$(basename "$dir")" --yes; return 1; }
  remember "$name" "$dir"
}

redirect notifications || true
redirect osd || true
if ((lock)); then redirect lock || true; fi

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
