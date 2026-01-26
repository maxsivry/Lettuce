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
