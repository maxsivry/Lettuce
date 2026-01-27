#!/usr/bin/env bash
set -euo pipefail

workspace_help() {
  cat <<'EOF'
Usage:
  lets workspace <branch> [options]
  lets workspace list [options]
  lets workspace rm <branch> [--force]
  lets workspace rm --all [--force]
  lets workspace repair

Options (create/open):
  --base <branch>   Base branch (default: main)
  --graphite        Use Graphite to create branch (requires gt)
  --name "<name>"   Display name for workspace
  --no-launch       Do not launch an editor
  --here            Open in current terminal
  --tab             Open in a new WezTerm tab
  --code            Launch VS Code
  --opencode        Launch OpenCode (default if available)

Defaults (create/open):
  Opens in a WezTerm tab when available, otherwise in the current terminal.
  Launches OpenCode if available, otherwise VS Code, otherwise no editor.

Options (list):
  --code            Launch VS Code
  --opencode        Launch OpenCode

Defaults (list):
  Opens in a WezTerm tab when available, otherwise in the current terminal.
  No editor is launched unless you pass --code or --opencode.

List behavior:
  lets workspace list opens an interactive picker (fzf). Choose a row to open it.
  It shows Lettuce workspaces plus the root checkout.
  If fzf is missing, install it or run with a branch name instead.

Examples:
  lets workspace feat/api-cleanup
  lets workspace list            # pick a workspace to open
  lets workspace list --tab
  lets workspace rm feat/api-cleanup
  lets workspace rm --all
  lets workspace repair
EOF
}

workspace_main() {
  local subcommand="${1:-}"
  case "$subcommand" in
    ""|-h|--help)
      workspace_help
      ;;
    list)
      shift
      workspace_list "$@"
      ;;
    repair)
      shift
      workspace_repair "$@"
      ;;
    rm)
      shift
      workspace_rm "$@"
      ;;
    *)
      workspace_open_or_create "$@"
      ;;
  esac
}

workspace_open_or_create() {
  local branch="${1:-}"
  shift || true
  if [[ -z "$branch" ]]; then
    die "Branch name required. Run 'lets workspace --help'."
  fi

  local base="main"
  local graphite=false
  local display_name=""
  local launch_mode=""
  local open_mode=""

  while [[ "$#" -gt 0 ]]; do
    case "$1" in
      --base)
        base="$2"
        shift 2
        ;;
      --graphite)
        graphite=true
        shift
        ;;
      --name)
        display_name="$2"
        shift 2
        ;;
      --no-launch)
        launch_mode="none"
        shift
        ;;
      --here)
        open_mode="here"
        shift
        ;;
      --tab)
        open_mode="tab"
        shift
        ;;
      --code)
        launch_mode="code"
        shift
        ;;
      --opencode)
        launch_mode="opencode"
        shift
        ;;
      -h|--help)
        workspace_help
        return
        ;;
      *)
        die "Unknown flag: $1"
        ;;
    esac
  done

  if [[ -z "$display_name" ]]; then
    display_name="$branch"
  fi

  if [[ -z "$open_mode" ]]; then
    open_mode="$(default_open_mode)"
  fi

  local root
  root="$(ensure_repo_root)"
  registry_init "$root"

  local existing_path=""
  while IFS= read -r line; do
    case "$line" in
      worktree\ *)
        existing_path="${line#worktree }"
        ;;
      branch\ refs/heads/*)
        local ref_branch="${line#branch refs/heads/}"
        if [[ "$ref_branch" == "$branch" && -n "$existing_path" ]]; then
          if [[ -d "$existing_path" ]]; then
            registry_upsert_workspace "$root" "$branch" "$display_name" "$existing_path" "$base"
            info "Workspace already exists at ${existing_path}."
            workspace_open_path "$existing_path" "$display_name" "$branch" "$open_mode" "$launch_mode"
            return
          fi
        fi
        ;;
    esac
  done < <(git_worktree_list_porcelain "$root")

  local folder
  folder="$(normalize_branch_to_folder "$branch")"
  local wt_dir="${root}/.worktrees/${folder}"
  mkdir -p "${root}/.worktrees"

  if [[ -d "$wt_dir" ]]; then
    info "Workspace already exists at ${wt_dir}."
    registry_upsert_workspace "$root" "$branch" "$display_name" "$wt_dir" "$base"
    workspace_open_path "$wt_dir" "$display_name" "$branch" "$open_mode" "$launch_mode"
    return
  fi

  if [[ "$graphite" == "true" ]]; then
    if ! is_command gt; then
      die "Graphite requested but 'gt' is not installed."
    fi
    local current_branch
    current_branch="$(git_current_branch "$root")"
    gt create "$branch"
    git -C "$root" checkout "$current_branch" >/dev/null 2>&1 || true
  fi

  local base_ref="$base"
  git_fetch_base origin "$base"
  if git_branch_exists_remote origin "$base"; then
    base_ref="origin/${base}"
  fi

  if git_branch_exists_local "$branch"; then
    git_worktree_add "$wt_dir" "$branch"
  else
    git_worktree_add "$wt_dir" -b "$branch" "$base_ref"
  fi

  registry_upsert_workspace "$root" "$branch" "$display_name" "$wt_dir" "$base"
  success "Workspace ready at ${wt_dir}."
  workspace_open_path "$wt_dir" "$display_name" "$branch" "$open_mode" "$launch_mode"
}

workspace_open_path() {
  local path="$1"
  local display_name="$2"
  local branch="$3"
  local open_mode="$4"
  local launch_mode="$5"

  local title
  if [[ "$display_name" != "$branch" ]]; then
    title="${display_name} — ${branch}"
  else
    title="${branch}"
  fi

  local launch_cmd=()
  case "$launch_mode" in
    "")
      if is_command opencode; then
        launch_cmd=(opencode .)
      elif is_command code; then
        launch_cmd=(code .)
      else
        launch_cmd=()
      fi
      ;;
    none)
      launch_cmd=()
      ;;
    code)
      launch_cmd=(code .)
      ;;
    opencode)
      launch_cmd=(opencode .)
      ;;
  esac

  if [[ "$open_mode" == "tab" && $(wezterm_is_available; echo $?) -eq 0 ]]; then
    local pane_id
    if [[ "${#launch_cmd[@]}" -gt 0 ]]; then
      pane_id="$(wezterm_spawn_tab "$path" "${SHELL:-/bin/bash}" -lc "$(printf '%q ' "${launch_cmd[@]}") ; exec ${SHELL:-/bin/bash}")"
    else
      pane_id="$(wezterm_spawn_tab "$path")"
    fi
    wezterm_set_tab_title "$pane_id" "$title"
    return
  fi

  if [[ "${#launch_cmd[@]}" -gt 0 ]]; then
    (cd "$path" && "${launch_cmd[@]}") || true
  else
    info "Workspace available at ${path}."
  fi
}

workspace_list() {
  local open_mode=""
  local launch_mode="none"
  while [[ "$#" -gt 0 ]]; do
    case "$1" in
      --code)
        launch_mode="code"
        ;;
      --opencode)
        launch_mode="opencode"
        ;;
      -h|--help)
        workspace_help
        return
        ;;
      *)
        die "Unknown flag: $1"
        ;;
    esac
    shift
  done

  if [[ -z "$open_mode" ]]; then
    open_mode="$(default_open_mode)"
  fi

  local root
  root="$(ensure_repo_root)"
  registry_init "$root"

  local selection
  selection="$(ui_pick_workspace "$root" --include-root)"
  local branch path
  branch="${selection%%|*}"
  path="${selection#*|}"
  workspace_open_path "$path" "$branch" "$branch" "$open_mode" "$launch_mode"
}

workspace_rm() {
  local branch=""
  local all=false
  local force=false
  while [[ "$#" -gt 0 ]]; do
    case "$1" in
      --all)
        all=true
        ;;
      --force)
        force=true
        ;;
      -h|--help)
        workspace_help
        return
        ;;
      *)
        if [[ -z "$branch" ]]; then
          branch="$1"
        else
          die "Unknown flag: $1"
        fi
        ;;
    esac
    shift
  done

  if [[ "$all" == "true" && -n "$branch" ]]; then
    die "Cannot combine a branch name with --all."
  fi

  if [[ "$all" == "false" && -z "$branch" ]]; then
    die "Branch name required for removal."
  fi

  local root
  root="$(ensure_repo_root)"

  if [[ "$all" == "true" ]]; then
    local any=false
    while IFS=$'\t' read -r ws_branch display path base; do
      [[ -z "$ws_branch" ]] && continue
      any=true
      if [[ -d "$path" ]] && git_is_dirty "$path" && [[ "$force" == "false" ]]; then
        die "Workspace ${ws_branch} has uncommitted changes. Use --force to remove all."
      fi
    done < <(registry_list_workspaces_tsv "$root")

    if [[ "$any" == "false" ]]; then
      info "No workspaces to remove."
      return
    fi

    while IFS=$'\t' read -r ws_branch display path base; do
      [[ -z "$ws_branch" ]] && continue
      if [[ -d "$path" ]]; then
        if [[ "$force" == "true" ]]; then
          git_worktree_remove "$path" --force
        else
          git_worktree_remove "$path"
        fi
      else
        warn "Workspace path missing on disk: ${ws_branch} (${path})"
      fi
      registry_remove_workspace "$root" "$ws_branch"
      if git_branch_exists_local "$ws_branch"; then
        if [[ "$force" == "true" ]]; then
          git branch -D "$ws_branch" >/dev/null 2>&1 || true
        else
          git branch -d "$ws_branch" >/dev/null 2>&1 || true
        fi
      fi
    done < <(registry_list_workspaces_tsv "$root")

    success "Removed all workspaces."
    return
  fi

  local folder
  folder="$(normalize_branch_to_folder "$branch")"
  local wt_dir="${root}/.worktrees/${folder}"

  if [[ ! -d "$wt_dir" ]]; then
    die "Workspace not found at ${wt_dir}."
  fi

  if git_is_dirty "$wt_dir" && [[ "$force" == "false" ]]; then
    die "Workspace has uncommitted changes. Use --force to remove."
  fi

  if [[ "$force" == "true" ]]; then
    git_worktree_remove "$wt_dir" --force
  else
    git_worktree_remove "$wt_dir"
  fi

  registry_remove_workspace "$root" "$branch"

  if git_branch_exists_local "$branch"; then
    if [[ "$force" == "true" ]]; then
      git branch -D "$branch" >/dev/null 2>&1 || true
    else
      git branch -d "$branch" >/dev/null 2>&1 || true
    fi
  fi

  success "Removed workspace ${branch}."
}

workspace_repair() {
  local root
  root="$(ensure_repo_root)"
  registry_init "$root"

  local count=0
  local expected_prefix="${root}/.worktrees/"
  local current_path=""

  while IFS= read -r line; do
    case "$line" in
      worktree\ *)
        current_path="${line#worktree }"
        ;;
      branch\ refs/heads/*)
        local ws_branch="${line#branch refs/heads/}"
        if [[ -n "$current_path" && "$current_path" == "${expected_prefix}"* ]]; then
          registry_upsert_workspace "$root" "$ws_branch" "$ws_branch" "$current_path" ""
          count=$((count + 1))
        fi
        ;;
    esac
  done < <(git_worktree_list_porcelain "$root")

  if [[ "$count" -eq 0 ]]; then
    info "No workspaces found to repair."
  else
    success "Repaired registry for ${count} workspace(s)."
  fi
}
