# Shared by install.sh and uninstall.sh. The installer records every folder it
# creates, with a fingerprint of what it put there. Only a folder that still
# matches its record is treated as the island's; anything else is yours.
plugins=$HOME/.config/omarchy/plugins
record=$HOME/.local/state/island-install
backups=$HOME/.local/state/island-backups
omarchy_shell=${OMARCHY_PATH:-/usr/share/omarchy}/shell/plugins
stages=()
trap '((${#stages[@]})) && rm -rf "${stages[@]}"' EXIT

# Every entry's type, mode and link target, and every file's contents. A second
# argument names one path to leave out.
fingerprint() {
  (cd "$1" && set -o pipefail && {
    find . -mindepth 1 -path ./.git -prune -o ! -path "./${2:-.}" -printf '%y %m %P -> %l\0' | sort -z &&
    find . -path ./.git -prune -o -type f ! -path "./${2:-.}" -print0 | sort -z | xargs -0r sha256sum
  } | sha256sum | cut -d' ' -f1)
}

# remember NAME DIR
remember() { mkdir -p "$record" && printf '%s\n%s\n' "$(basename "$2")" "$(fingerprint "$2")" > "$record/$1"; }

# recorded NAME: the folder the record names, if it is still there
recorded() {
  local dir
  [[ -f $record/$1 ]] || return 1
  dir=$(head -n1 "$record/$1")
  [[ -n $dir && $dir != */* && $dir != .* && -d $plugins/$dir ]] && echo "$plugins/$dir"
}

unchanged() {
  local now
  [[ ! -L $2 && $(head -n1 "$record/$1") == "$(basename "$2")" ]] || return 1
  now=$(fingerprint "$2") || return 1
  [[ $(sed -n 2p "$record/$1") == "$now" ]]
}

# A new folder each time, so an earlier backup is never written over.
backup() {
  local to
  mkdir -p "$backups" && to=$(mktemp -d "$backups/$(basename "$1").$(date +%Y%m%d-%H%M%S).XXXX") && cp -a "$1/." "$to/" && echo "$to"
}

new_stage() { mkdir -p "$plugins" && stage=$(mktemp -d "$plugins/.island-stage.XXXXXX") && stages+=("$stage"); }

# build NAME: the built-in plugin with the island's patch, in $stage
build() {
  new_stage || return 1
  cp -aL "$omarchy_shell/$1/." "$stage/" || return 1
  patch -s -f --no-backup-if-mismatch -d "$stage" -p1 < "$here/patches/$1.patch" >/dev/null || return 1
  if [[ $1 == lock ]]; then cp "$here/lock/LockIsland.qml" "$stage/" || return 1; fi
}

# The manifest "omarchy plugin clone" writes for the build in $stage.
clone_manifest() {
  jq --arg id "$1" --arg name "My $(jq -r '.name // .id' "$stage/manifest.json")" --arg sourceId "$(jq -r .id "$stage/manifest.json")" '
    .id = $id | .name = $name |
    if (.barWidget | type) == "object" then .barWidget.displayName = $name else . end |
    .omarchy = ((if (.omarchy | type) == "object" then .omarchy else {} end) + { clonedFrom: $sourceId }) |
    del(.omarchy.clonePaths)' "$stage/manifest.json"
}

# same_as_built DIR: DIR is exactly what cloning and patching would give
same_as_built() {
  [[ ! -L $1 && -f $1/manifest.json && ! -L $1/manifest.json ]] || return 1
  [[ $(fingerprint "$stage" manifest.json) == "$(fingerprint "$1" manifest.json)" ]] || return 1
  cmp -s <(clone_manifest "$(basename "$1")") "$1/manifest.json"
}

# swap STAGE DIR: put the staged folder in DIR's place, or leave DIR as it was
swap() {
  local aside=$plugins/.island-aside.$$
  mv "$2" "$aside" || return 1
  if mv "$1" "$2"; then rm -rf "$aside"; else mv "$aside" "$2"; return 1; fi
}

clone_of() {
  local m
  for m in "$plugins"/*/manifest.json; do
    [[ -f $m && $(jq -r '.omarchy.clonedFrom // empty' "$m") == "omarchy.$1" ]] && { dirname "$m"; return; }
  done
  return 0   # none is not a failure: callers run under set -e
}
