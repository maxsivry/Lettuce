# Lettuce (lets)

Lettuce is a local-first CLI that manages parallel git worktree workspaces and a disposable preview branch so you can prepare a runnable checkout without manual setup.

## Dependencies
Required:
- Git: https://git-scm.com/downloads
- Bash (macOS/Linux default)

Optional (feature-gated):
- fzf (interactive lists): https://github.com/junegunn/fzf
- WezTerm (tab spawning when inside WezTerm): https://wezfurlong.org/wezterm/
- OpenCode CLI (`opencode`) for editor launch: https://opencode.ai
- Graphite CLI (`gt`) for `--graphite`: https://graphite.dev/docs/graphite-cli

## Setup
1) Install dependencies (optional tools enable extra features):
- WezTerm (tab spawning): https://wezfurlong.org/wezterm/
- OpenCode CLI (`opencode`) for editor launch: https://opencode.ai
- fzf (interactive lists): https://github.com/junegunn/fzf
- Graphite CLI (`gt`) for `--graphite`: https://graphite.dev/docs/graphite-cli

2) Install Lettuce and verify readiness:
```bash
./install.sh
lets doctor
```

## Core concepts
- **Workspace**: one branch, one worktree, one folder under `.worktrees/`.
- **Preview**: a disposable local branch (`preview`) that is force-reset to a target branch.
- **Registry**: `.lettuce/workspaces.json` stores display names and ownership so interactive lists only show Lettuce-managed workspaces.
- **Safety**: Lettuce never rewrites history or force-switches the root checkout.

## Quick start (under 2 minutes)
```bash
git clone <lettuce-repo-url> ~/src/lettuce
cd ~/src/lettuce
./install.sh

cd /path/to/your-repo
lets workspace feat/example
lets preview feat/example
```

## How it works in a real repo
1) Create or open a workspace for a branch:
```bash
lets workspace feat/my-branch
```
This creates a git worktree at `.worktrees/feat__my-branch` and opens it in a new tab (WezTerm) when available.

2) Preview a branch without touching your current checkout:
```bash
lets preview feat/my-branch
```
This resets the local `preview` branch to the target and opens a preview tab when possible.

3) Clean up a workspace:
```bash
lets workspace rm feat/my-branch
```
To remove all workspaces at once:
```bash
lets workspace rm --all --force
```

## Command overview
- `lets workspace <branch>`: create or open a worktree workspace.
- `lets workspace list`: interactive picker (fzf).
- `lets workspace rm <branch>`: remove worktree safely.
- `lets workspace rm --all`: remove all worktrees safely.
- `lets workspace repair`: rebuild the workspace registry by scanning `.worktrees/`.
- `lets preview [branch]`: reset the local `preview` branch to a target branch and open a preview tab when possible.
- `lets status`: summary of workspaces and preview.
- `lets doctor`: dependency and registry checks.

## Mental model
```
repo/
  .worktrees/
    feat__example/   -> workspace (branch feat/example)
  .lettuce/
    workspaces.json  -> registry
```

## Where data lives
- `.worktrees/`: all workspace checkouts (one per branch).
- `.lettuce/workspaces.json`: registry of Lettuce-managed workspaces.
- `preview` branch: a local branch used for preview (no worktree or files under `.lettuce/`).

## Workspace behavior
**Command:** `lets workspace <branch_name>`

What it does:
- Creates (or opens) a dedicated git worktree for `<branch_name>` under `.worktrees/`.
- Opens that worktree in a new WezTerm tab when available (or the current terminal if not).

When the git branch **does not exist**:
- Lettuce creates the branch from the base branch (default `main`, or `--base <branch>`).
- Then it creates the worktree and opens it.

When the git branch **already exists**:
- If there is **no existing worktree**, Lettuce creates a worktree for it and opens it.
- If a worktree **already exists**, Lettuce reuses that worktree and opens it (no error).

If OpenCode is not installed:
- Lettuce falls back to VS Code (`code`) if available.
- If neither is available, it opens the terminal tab only (no editor).

When run inside a worktree:
- Lettuce operates relative to that worktree’s root, which can make status/registry output look empty.
- Recommendation: run `lets workspace ...` from the **repo root** (not a worktree) for consistent results.

Flags:
- `--base <branch>`: base branch to create from (default: `main`).
- `--graphite`: create the branch via Graphite (`gt create`).
- `--name "<name>"`: display name in the registry/UI.
- `--no-launch`: do not launch a tab/editor.
- `--here`: open in current terminal.
- `--tab`: open in a new WezTerm tab (if available).
- `--code`: open in VS Code.
- `--opencode`: open in OpenCode.

**Command:** `lets workspace list`

Flags:
- `--code`: open selection in VS Code.
- `--opencode`: open selection in OpenCode.

Behavior:
- Uses `fzf` for interactive selection; errors if `fzf` is missing.

**Command:** `lets workspace rm <branch>`

Flags:
- `--force`: remove even if the worktree is dirty.
- `--all`: remove all workspaces (use with `--force` to remove dirty ones).

Edge cases:
- **Dirty worktree**: refuses removal unless `--force` is provided.
- **Missing path**: warns and continues (for `--all`).

**Command:** `lets workspace repair`

Behavior:
- Rebuilds `.lettuce/workspaces.json` by scanning `.worktrees/` via `git worktree list --porcelain`.

## Preview behavior
**Command:** `lets preview [branch]`

What it does:
- Resets the local `preview` branch to the target branch.
- Opens a preview tab (WezTerm) in the repo root and checks out `preview` there when possible.

When the branch argument **is omitted**:
- Uses the currently checked-out branch.
- If HEAD is detached, it errors and asks for an explicit branch.

When the target branch **does not exist locally**:
- It errors and asks you to create or fetch the branch first.

When the working tree **is dirty**:
- It errors to avoid accidental loss (uncommitted changes or untracked files block preview).
- Tip: ignore `.lettuce/` and `.worktrees/` in `.gitignore` to keep the root clean.

When `preview` is **checked out in any worktree**:
- It errors with a clear message (Git refuses to move a checked-out branch).
- Switch that worktree to another branch, then retry.

When a legacy `preview/run` branch **still exists**:
- It blocks `preview` creation. Delete it once: `git branch -D preview/run`.

When WezTerm **is unavailable**:
- The command still succeeds, but no new tab is opened.

Flags: none.

**Command:** `lets preview status`
- Prints the current `preview` branch commit if it exists.

## Common pitfalls
- **Running inside a worktree**: some commands may read `.lettuce/` from the worktree instead of the repo root. If output looks empty, re-run from the root repo.
- **Preview branch conflicts**: if an old `preview/run` branch exists, delete it (`git branch -D preview/run`) so `preview` can be created.
- **WezTerm tabs**: preview tabs open only when WezTerm is detected; otherwise the command still succeeds without opening a tab.

## Troubleshooting
- `lets preview` fails with exit 128:
  - Check if `preview/run` exists and delete it.
  - Ensure `preview` is not checked out in another worktree.
- `lets status` shows no workspaces:
  - Run the command from the repo root (not a worktree).
- `.lettuce/preview` or `.lettuce/preview.json` exists:
  - These are leftovers from the old preview system; remove them safely.

## Installation (macOS Intel)
```bash
git clone <lettuce-repo-url> ~/src/lettuce
cd ~/src/lettuce
chmod +x lets
ln -sf "$(pwd)/lets" /usr/local/bin/lets
```

### Other platforms
- **macOS Apple Silicon**: use `/opt/homebrew/bin`.
- **Linux**: use `/usr/local/bin` or `~/bin`.
- **WSL**: follow Linux instructions.

## Safety guarantees
- Root checkout is never switched by Lettuce.
- Workspaces are isolated per branch worktree.
- Preview only rewrites the local `preview` branch and never touches your workspaces.

## Known limitations (v0)
- Shell implementation (bash); no Windows-native support.
- Interactive selection requires `fzf`.
- Graphite integration is best-effort and restores the original branch.

## Roadmap
- **v0.1**: richer registry repair and conflict UX.
- **v0.2**: move core to a compiled language for speed and portability.
