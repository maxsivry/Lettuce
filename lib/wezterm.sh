#!/usr/bin/env bash
set -euo pipefail

wezterm_is_available() {
  [[ -n "${WEZTERM_PANE:-}" ]] || return 1
  if command -v wezterm >/dev/null 2>&1; then
    return 0
  fi
  if [[ -x "/Applications/WezTerm.app/Contents/MacOS/wezterm" ]]; then
    return 0
  fi
  return 1
}

_wezterm_cli() {
  if command -v wezterm >/dev/null 2>&1; then
    wezterm "$@"
  elif [[ -x "/Applications/WezTerm.app/Contents/MacOS/wezterm" ]]; then
    "/Applications/WezTerm.app/Contents/MacOS/wezterm" "$@"
  else
    return 127
  fi
}

wezterm_spawn_tab() {
  local cwd="$1"
  shift
  local pane_id
  if [[ "$#" -gt 0 ]]; then
    pane_id="$(_wezterm_cli cli spawn --cwd "$cwd" -- "$@" | tail -n 1 || true)"
  else
    pane_id="$(_wezterm_cli cli spawn --cwd "$cwd" -- "${SHELL:-/bin/bash}" | tail -n 1 || true)"
  fi
  echo "$pane_id"
}

wezterm_set_tab_title() {
  local pane_id="$1"
  local title="$2"
  if [[ -n "$pane_id" ]]; then
    _wezterm_cli cli set-tab-title --pane-id "$pane_id" "$title" >/dev/null 2>&1 || true
  else
    _wezterm_cli cli set-tab-title "$title" >/dev/null 2>&1 || true
  fi
}

wezterm_has_pane_with_cwd() {
  local cwd="$1"
  local cwd_real
  cwd_real="$(realpath_safe "$cwd")"

  local json
  if json="$(_wezterm_cli cli list --format json 2>/dev/null)"; then
    python3 - <<'PY' "$json" "$cwd_real"
import json
import os
import sys
from urllib.parse import urlparse, unquote

raw, target = sys.argv[1:3]
try:
    data = json.loads(raw)
except json.JSONDecodeError:
    sys.exit(1)

def normalize(value):
    if not value:
        return ""
    if value.startswith("file://"):
        parsed = urlparse(value)
        return os.path.realpath(unquote(parsed.path))
    return os.path.realpath(value)

target = os.path.realpath(target)
for pane in data:
    cwd = pane.get("cwd") or pane.get("current_working_dir") or ""
    if normalize(cwd) == target:
        sys.exit(0)
sys.exit(1)
PY
    return $?
  fi

  _wezterm_cli cli list 2>/dev/null | grep -F "$cwd_real" >/dev/null 2>&1
}

wezterm_preview_tab_status() {
  local root="$1"
  local root_real
  root_real="$(realpath_safe "$root")"

  local json
  if ! json="$(_wezterm_cli cli list --format json 2>/dev/null)"; then
    echo "unknown"
    return 0
  fi

  python3 - <<'PY' "$json" "$root_real"
import json
import os
import sys
from urllib.parse import urlparse, unquote

raw, target = sys.argv[1:3]
try:
    data = json.loads(raw)
except json.JSONDecodeError:
    print("unknown")
    sys.exit(0)

def normalize(value):
    if not value:
        return ""
    if value.startswith("file://"):
        parsed = urlparse(value)
        return os.path.realpath(unquote(parsed.path))
    return os.path.realpath(value)

title_keys = ("tab_title", "title", "window_title")
target = os.path.realpath(target)
has_any_title = False
cwd_match_without_title = False

for pane in data:
    cwd = pane.get("cwd") or pane.get("current_working_dir") or ""
    if normalize(cwd) != target:
        continue
    title = ""
    for key in title_keys:
        if key in pane and pane.get(key):
            title = str(pane.get(key))
            break
    if title:
        has_any_title = True
        if title.lower().startswith("preview"):
            print("exists")
            sys.exit(0)
    else:
        cwd_match_without_title = True

if cwd_match_without_title:
    print("unknown")
    sys.exit(0)

if not has_any_title:
    print("unknown")
    sys.exit(0)

print("absent")
PY
}
