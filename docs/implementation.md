# Preview Branch Reset (Implementation Plan)

## Goal
Make `lets preview` usable without manual setup by reusing the root checkout and force-updating a dedicated local preview branch. This avoids worktrees and file sync, so existing local setup (node_modules, .env, Prisma, etc.) remains usable for `yarn watch`.

Core behavior: `lets preview` only rewrites a local branch named `preview` in the root repo, and that branch is disposable. It must not mutate any other branch or delete uncommitted changes.

## Non-goals
- Do not create or manage a separate preview worktree.
- Do not copy or sync any files between directories.
- Do not preserve local commits or uncommitted changes on the `preview` branch.
- Do not introduce new external dependencies beyond `bash` and `git`.

## User Experience (Definitive Behavior)

### Default command: `lets preview [branch]`
Purpose: reset the root repo’s local `preview` branch to a target branch and leave the preview tab/session on that branch for running the app, while keeping the current tab/session on its original branch.

Behavior:
1. Must be run inside a git repo (use `ensure_repo_root`).
2. If a branch argument is provided, use it as the target. If no argument is provided, use the currently checked-out branch as the target; if HEAD is detached, print a message and exit.
3. If the target branch does not exist, print a message and exit.
4. If the working tree is dirty, print a message and exit without changing branches or refs.
5. Ensure a local branch named `preview` exists. If it does not exist, create it at the target branch.
6. Hard reset `preview` to the target branch (`git reset --hard <target>`), discarding any uncommitted or committed changes on `preview`.
7. Open a new tab for the preview branch unless one is already open (default behavior). A preview tab is "already open" when a WezTerm pane exists with CWD at the repo root and `HEAD=preview`; if detection fails or WezTerm is unavailable, skip opening a new tab. The current tab/session must remain on the original branch and should not run `git checkout preview`.
8. In the preview tab/session, checkout `preview` in the root repo.
9. Print a concise summary: previous HEAD, new target, and reminder that `preview` is disposable.

Flags:
- None. Dirty working trees must be refused to avoid deleting uncommitted changes.

Notes:
- Local setup is reused (node_modules, .env, caches, DB state). `lets preview` does not manage or validate them.
- The user is responsible for ensuring the repo is bootstrapped (e.g., `yarn install`, `yarn set:env`, migrations).
- `lets preview` must never modify the current branch ref; only `preview` may be updated.

## Data and Files
No new files or config are created. There is no `.lettuce/preview-setup.json`.

## Safety Rules
- `preview` is always treated as disposable.
- Any local changes or commits on `preview` may be lost.
- Other branches and the current session’s branch/worktree must not be mutated.

## Implementation Details (Concrete Steps)

### 1) Update `lets preview`
- Resolve repo root via `ensure_repo_root`.
- Determine target ref (positional arg or `--branch`).
- If working tree is dirty, exit without side effects.
- Ensure local `preview` branch exists (create if missing).
- Hard reset `preview` to target (no checkout in the current session).
- Open preview tab and checkout `preview` there.

### 2) Remove preview setup/sync
- Delete any `preview setup` command routing.
- Remove local config handling and sync helpers.
- Remove `.lettuce/preview-setup.json` and `.worktrees` gitignore changes if they are only for preview.

### 3) Documentation
- Update `README.md` to describe the `preview` branch reset behavior and its safety tradeoffs.
- Add a warning that `preview` is disposable and will be force-reset.

## Acceptance Criteria

- `lets preview [branch]` always leaves the preview tab/session on `preview`, reset to the target branch, and leaves the current tab/session on its original branch.
- Local setup is reused; no file sync occurs.
- `preview` can be safely discarded and recreated at any time.

## Testing Checklist

1. Run `lets preview some-branch` and confirm `preview` resets to that branch.
2. Make a commit on `preview`, rerun `lets preview some-branch`, and confirm the commit is discarded.
3. Run without an argument while on a branch and confirm `preview` resets to that branch.
4. Run without an argument while in detached HEAD and confirm it errors with a helpful message.
5. Run with a non-existent branch and confirm it errors with a helpful message.
