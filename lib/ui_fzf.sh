#!/usr/bin/env bash
set -euo pipefail

ui_require_fzf() {
  if ! command -v fzf >/dev/null 2>&1; then
    die "fzf is required for interactive selection."
  fi
}

ui_pick_workspace() {
  local root="$1"
  shift
  local include_root=false
  local include_preview=false
  while [[ "$#" -gt 0 ]]; do
    case "$1" in
      --include-root)
        include_root=true
        ;;
      --include-preview)
        include_preview=true
        ;;
    esac
    shift
  done

  ui_require_fzf

  local rows=()
  while IFS=$'\t' read -r branch display path base; do
    [[ -z "$branch" ]] && continue
    rows+=("${display}\t${branch}\t${path}")
  done < <(registry_list_workspaces_tsv "$root")

  # The registry is the source of truth for Lettuce-managed workspaces.

  if [[ "${include_root}" == "true" ]]; then
    rows+=("root\t(root)\t${root}")
  fi

  if [[ "${include_preview}" == "true" ]]; then
    local preview_path
    preview_path="$(registry_get_preview_field "$root" "previewWorktreePath" 2>/dev/null || true)"
    if [[ -n "$preview_path" ]]; then
      rows+=("preview\t(preview)\t${preview_path}")
    fi
  fi

  if [[ "${#rows[@]}" -eq 0 ]]; then
    die "No Lettuce workspaces found. Create one with 'lets workspace <branch>'."
  fi

  local selection
  selection="$(printf "%b\n" "${rows[@]}" | fzf --with-nth=1,2 --delimiter=$'\t' --prompt="workspace> " --header="display\tbranch\tpath")"
  if [[ -z "$selection" ]]; then
    exit 1
  fi

  local branch path
  branch="$(echo "$selection" | awk -F'\t' '{print $2}')"
  path="$(echo "$selection" | awk -F'\t' '{print $3}')"
  echo "${branch}|${path}"
}
