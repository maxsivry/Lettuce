#!/usr/bin/env bash
set -euo pipefail

wezterm_is_available() {
  [[ -n "${WEZTERM_PANE:-}" ]] && command -v wezterm >/dev/null 2>&1
}

wezterm_spawn_tab() {
  local cwd="$1"
  shift
  local pane_id
  if [[ "$#" -gt 0 ]]; then
    pane_id="$(wezterm cli spawn --cwd "$cwd" -- "$@" | tail -n 1 || true)"
  else
    pane_id="$(wezterm cli spawn --cwd "$cwd" -- "${SHELL:-/bin/bash}" | tail -n 1 || true)"
  fi
  echo "$pane_id"
}

wezterm_set_tab_title() {
  local pane_id="$1"
  local title="$2"
  if [[ -n "$pane_id" ]]; then
    wezterm cli set-tab-title --pane-id "$pane_id" "$title" >/dev/null 2>&1 || true
  else
    wezterm cli set-tab-title "$title" >/dev/null 2>&1 || true
  fi
}
