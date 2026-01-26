#!/usr/bin/env bash
set -euo pipefail

preview_help() {
  cat <<'EOF'
Usage:
  lets preview [<branch>] [--base <branch>] [--tab | --tab-if-missing] [--no-launch]
  lets preview reset [--base <branch>]
  lets preview status

Preview rebuilds a dedicated worktree projection:
  base + workspace branch -> .lettuce/preview

Defaults:
  - If <branch> is omitted, pick one via an interactive list (fzf).
  - Base branch defaults to main.
  - No tab is opened unless you pass --tab or --tab-if-missing.

Options:
  --tab             Open a WezTerm tab at the preview worktree.
  --tab-if-missing  Open a WezTerm tab only if one is not already at the preview cwd.
  --no-launch       Do not open a tab (default).
EOF
}

preview_main() {
  local subcommand="${1:-}"
  case "$subcommand" in
    ""|-h|--help)
      preview_help
      ;;
    reset)
      shift
      preview_reset "$@"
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

preview_ensure_worktree() {
  local root="$1"
  local base="$2"
  registry_preview_init "$root"
  local preview_dir="${root}/.lettuce/preview"
  local base_ref="$base"
  git_fetch_base origin "$base"
  if git_branch_exists_remote origin "$base"; then
    base_ref="origin/${base}"
  fi

  if [[ ! -d "$preview_dir" ]]; then
    # Keep git progress visible while keeping stdout clean for callers.
    git_worktree_add "$preview_dir" -B "preview/run" "$base_ref" 1>&2
  fi

  registry_set_preview_state "$root" "$preview_dir" "$base" ""
  echo "$preview_dir"
}

preview_run() {
  local branch="${1:-}"
  shift || true
  local base="main"
  local open_mode="none"
  while [[ "$#" -gt 0 ]]; do
    case "$1" in
      --base)
        base="$2"
        shift 2
        ;;
      --tab)
        open_mode="tab"
        shift
        ;;
      --tab-if-missing)
        open_mode="tab-if-missing"
        shift
        ;;
      --no-launch)
        open_mode="none"
        shift
        ;;
      -h|--help)
        preview_help
        return
        ;;
      *)
        die "Unknown flag: $1"
        ;;
    esac
  done

  local root
  root="$(ensure_repo_root)"
  registry_init "$root"

  if [[ -z "$branch" ]]; then
    local selection
    selection="$(ui_pick_workspace "$root")"
    branch="${selection%%|*}"
  fi

  local preview_dir
  preview_dir="$(preview_ensure_worktree "$root" "$base")"

  if git_is_dirty "$preview_dir"; then
    die "Preview worktree has uncommitted changes. Clean it before rebuilding."
  fi

  local base_ref="$base"
  if git_branch_exists_remote origin "$base"; then
    base_ref="origin/${base}"
  fi

  git_checkout_branch_in_worktree "$preview_dir" "preview/run" >/dev/null
  git_reset_hard "$preview_dir" "$base_ref" >/dev/null
  if ! git_merge_noedit "$preview_dir" "$branch" >/dev/null; then
    die "Merge conflict in preview. Resolve in ${preview_dir} or run 'lets preview reset'."
  fi

  registry_set_preview_state "$root" "$preview_dir" "$base" "$branch"
  success "Preview loaded: ${branch} -> ${preview_dir}"

  if [[ "$open_mode" != "none" ]]; then
    if wezterm_is_available; then
      if [[ "$open_mode" == "tab-if-missing" ]] && wezterm_has_pane_with_cwd "$preview_dir"; then
        return
      fi
      local pane_id
      pane_id="$(wezterm_spawn_tab "$preview_dir")"
      wezterm_set_tab_title "$pane_id" "preview - ${branch}"
    else
      warn "WezTerm not available; skipping preview tab."
    fi
  fi
}

preview_reset() {
  local base="main"
  while [[ "$#" -gt 0 ]]; do
    case "$1" in
      --base)
        base="$2"
        shift 2
        ;;
      -h|--help)
        preview_help
        return
        ;;
      *)
        die "Unknown flag: $1"
        ;;
    esac
  done

  local root
  root="$(ensure_repo_root)"
  registry_init "$root"
  local preview_dir
  preview_dir="$(preview_ensure_worktree "$root" "$base")"

  if git_is_dirty "$preview_dir"; then
    die "Preview worktree has uncommitted changes. Clean it before resetting."
  fi

  local base_ref="$base"
  if git_branch_exists_remote origin "$base"; then
    base_ref="origin/${base}"
  fi

  git_checkout_branch_in_worktree "$preview_dir" "preview/run"
  git_reset_hard "$preview_dir" "$base_ref"
  registry_set_preview_state "$root" "$preview_dir" "$base" ""
  success "Preview reset to ${base_ref}."
}

preview_status() {
  local root
  root="$(ensure_repo_root)"
  registry_preview_init "$root"

  local preview_dir
  preview_dir="$(registry_get_preview_field "$root" "previewWorktreePath")"
  local base
  base="$(registry_get_preview_field "$root" "base")"
  local loaded
  loaded="$(registry_get_preview_field "$root" "loadedBranch")"

  echo "Preview worktree: ${preview_dir:-"(not created)"}"
  echo "Base: ${base:-"(unknown)"}"
  echo "Loaded branch: ${loaded:-"(none)"}"
  if [[ -n "$preview_dir" && -d "$preview_dir" ]]; then
    local branch
    branch="$(git_current_branch "$preview_dir")"
    local commit
    commit="$(git -C "$preview_dir" rev-parse --short HEAD)"
    local dirty="clean"
    if git_is_dirty "$preview_dir"; then
      dirty="dirty"
    fi
    echo "Current: ${branch} @ ${commit} (${dirty})"
  fi
}
