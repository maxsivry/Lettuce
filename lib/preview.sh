#!/usr/bin/env bash
set -euo pipefail

preview_help() {
  cat <<'EOF'
Usage:
  lets preview [<branch>]
  lets preview status

Preview resets a local disposable branch:
  preview -> <target branch>

Defaults:
  - If <branch> is omitted, use the currently checked-out branch.
  - If HEAD is detached, exit with a helpful message.
  - A preview tab is opened by default when possible.
EOF
}

preview_main() {
  local subcommand="${1:-}"
  case "$subcommand" in
    ""|-h|--help)
      preview_help
      ;;
    status)
      shift
      preview_status "$@"
      ;;
    *)
      preview_run "$@"
      ;;
  esac
}

preview_run() {
  local target="${1:-}"
  shift || true
  if [[ "$#" -gt 0 ]]; then
    die "Unknown flag or extra argument: $1"
  fi

  local root
  root="$(ensure_repo_root)"

  if git_is_dirty "$root"; then
    die "Working tree has uncommitted changes. Clean or stash before running preview."
  fi

  if [[ -z "$target" ]]; then
    target="$(git_current_branch "$root" 2>/dev/null || true)"
    if [[ -z "$target" || "$target" == "HEAD" ]]; then
      die "Detached HEAD. Provide a target branch."
    fi
  fi

  if ! git_branch_exists_local "$target"; then
    die "Target branch not found: ${target}"
  fi

  local preview_in_use=""
  local current_path=""
  while IFS= read -r line; do
    case "$line" in
      worktree\ *)
        current_path="${line#worktree }"
        ;;
      branch\ refs/heads/preview)
        if [[ -n "$current_path" ]]; then
          preview_in_use="$current_path"
          break
        fi
        ;;
    esac
  done < <(git_worktree_list_porcelain "$root")

  if [[ -n "$preview_in_use" ]]; then
    die "Preview branch is currently checked out at ${preview_in_use}. Switch that worktree to another branch and retry."
  fi

  local head_branch
  head_branch="$(git_current_branch "$root" 2>/dev/null || true)"
  local head_commit
  head_commit="$(git -C "$root" rev-parse --short HEAD 2>/dev/null || true)"

  git -C "$root" branch -f preview "$target" >/dev/null 2>&1
  success "Preview ready: ${head_branch:-"(unknown)"} @ ${head_commit:-"(unknown)"} -> ${target}. Preview branch updated."

  if wezterm_is_available; then
    local preview_status
    preview_status="$(wezterm_preview_tab_status "$root")"
    if [[ "$preview_status" != "exists" ]]; then
      local pane_id
      pane_id="$(wezterm_spawn_tab "$root" "${SHELL:-/bin/bash}" -lc "git checkout preview >/dev/null 2>&1; exec ${SHELL:-/bin/bash}")"
      wezterm_set_tab_title "$pane_id" "preview - ${target}"
    fi
  fi
}

preview_status() {
  local root
  root="$(ensure_repo_root)"
  if git_branch_exists_local "preview"; then
    local commit
    commit="$(git -C "$root" rev-parse --short preview)"
    echo "Preview branch: preview @ ${commit}"
  else
    echo "Preview branch: (not created)"
  fi
}
