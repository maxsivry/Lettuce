#!/usr/bin/env bash
set -euo pipefail

git_root() {
  git rev-parse --show-toplevel
}

git_is_dirty() {
  local path="$1"
  [[ -n "$(git -C "$path" status --porcelain)" ]]
}

git_branch_exists_local() {
  local branch="$1"
  git show-ref --verify --quiet "refs/heads/${branch}"
}

git_branch_exists_remote() {
  local remote="$1"
  local branch="$2"
  git ls-remote --exit-code --heads "$remote" "$branch" >/dev/null 2>&1
}

git_fetch_base() {
  local remote="$1"
  local base="$2"
  git fetch "$remote" "$base" >/dev/null 2>&1 || true
}

git_worktree_add() {
  git worktree add "$@"
}

git_worktree_remove() {
  git worktree remove "$@"
}

git_worktree_list_porcelain() {
  git worktree list --porcelain
}

git_current_branch() {
  local path="$1"
  git -C "$path" rev-parse --abbrev-ref HEAD
}

git_checkout_branch_in_worktree() {
  local path="$1"
  local branch="$2"
  git -C "$path" checkout "$branch"
}

git_reset_hard() {
  local path="$1"
  local ref="$2"
  git -C "$path" reset --hard "$ref"
}

git_merge_noedit() {
  local path="$1"
  local branch="$2"
  git -C "$path" merge --no-edit "$branch"
}
