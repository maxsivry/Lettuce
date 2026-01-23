#!/usr/bin/env bash
set -euo pipefail

die() {
  echo "Lettuce: $*" >&2
  exit 1
}

info() {
  echo "ℹ️  $*"
}

warn() {
  echo "⚠️  $*" >&2
}

success() {
  echo "✅ $*"
}

is_command() {
  command -v "$1" >/dev/null 2>&1
}

ensure_repo_root() {
  local root
  root="$(git rev-parse --show-toplevel 2>/dev/null)" || die "Not inside a git repository."
  echo "$root"
}

normalize_branch_to_folder() {
  echo "${1//\//__}"
}

realpath_safe() {
  python3 - <<'PY' "$1"
import os, sys
print(os.path.realpath(sys.argv[1]))
PY
}

default_open_mode() {
  if wezterm_is_available; then
    echo "tab"
  else
    echo "here"
  fi
}
