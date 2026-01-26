#!/usr/bin/env bash
set -euo pipefail

doctor_help() {
  cat <<'EOF'
Usage:
  lets doctor

Checks dependencies and repository health.
EOF
}

status_main() {
  if [[ "${1:-}" == "-h" || "${1:-}" == "--help" ]]; then
    cat <<'EOF'
Usage:
  lets status

Shows Lettuce-managed workspaces and preview state.

Workspace fields:
  [exists]  Worktree directory is present on disk.
  clean     No uncommitted changes in that worktree (per `git status --porcelain`).
  dirty     Uncommitted changes exist in that worktree.

Preview fields:
  Preview worktree: Path to the preview worktree (created by `lets preview`).
  Base: Base branch used for preview (default: main).
  Loaded branch: Workspace branch merged into preview.
  Current: Current branch/commit in preview and its clean/dirty state.
EOF
    return
  fi

  local root
  root="$(ensure_repo_root)"
  registry_init "$root"

  echo "Lettuce workspaces:"
  local any=false
  while IFS=$'\t' read -r branch display path base; do
    [[ -z "$branch" ]] && continue
    any=true
    local exists="missing"
    local dirty="unknown"
    local current=""
    if [[ -d "$path" ]]; then
      exists="exists"
      if git_is_dirty "$path"; then
        dirty="dirty"
      else
        dirty="clean"
      fi
      current="$(git_current_branch "$path" 2>/dev/null || true)"
    fi
    printf "  - %s (%s) [%s] %s\n" "$branch" "$display" "$exists" "$dirty"
    if [[ -n "$current" ]]; then
      printf "    branch: %s\n" "$current"
    fi
  done < <(registry_list_workspaces_tsv "$root")

  if [[ "$any" == "false" ]]; then
    echo "  (none)"
  fi

  echo ""
  echo "Preview:"
  preview_status
}

doctor_main() {
  local root
  root="$(ensure_repo_root)"
  echo "Lettuce doctor"
  echo "Repo: ${root}"

  if is_command git; then
    success "git available"
  else
    die "git not found"
  fi

  if [[ -d "${root}/.worktrees" ]]; then
    success ".worktrees exists"
  else
    warn ".worktrees missing (will be created on first workspace)"
  fi

  if is_command fzf; then
    success "fzf available"
  else
    warn "fzf not found (interactive list disabled)"
  fi

  if [[ -n "${WEZTERM_PANE:-}" ]]; then
    if is_command wezterm; then
      success "wezterm CLI available"
    else
      warn "wezterm pane detected but CLI missing"
    fi
  fi

  local issues=0
  while IFS=$'\t' read -r branch display path base; do
    [[ -z "$branch" ]] && continue
    if [[ ! -d "$path" ]]; then
      warn "Registered workspace missing: ${branch} (${path})"
      issues=$((issues + 1))
    fi
  done < <(registry_list_workspaces_tsv "$root")

  if [[ "$issues" -eq 0 ]]; then
    success "Registry paths look good"
  fi
}
