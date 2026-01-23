# Lettuce (lets) — v0 Implementation Plan

Date: 2026-01-23  
Scope: v0 (local-first CLI) implementing **parallel git worktree workspaces + deterministic preview projection + safe cleanup + interactive navigation**, with WezTerm tab spawning/titling and optional Graphite integration.

This plan assumes:
- The product name is **Lettuce**
- The CLI binary name is **`lets`**
- The repo uses **git worktrees** for isolation
- Agent workspaces live under: **`<repo>/.worktrees/*`**
- Lettuce state lives under: **`<repo>/.lettuce/`**

---

## 0. Principles (non-negotiables)

These are the constraints that should shape every implementation detail.

1. **Never corrupt git state**
   - No operation should destroy commits, overwrite uncommitted changes, or silently rebase/force.

2. **Idempotent commands**
   - Running the same command twice should either:
     - do nothing and report “already exists”, or
     - deterministically converge to the same correct state.

3. **Root checkout must not be switched**
   - Especially for preview. Root stays “parked”.
   - Preview must live in a dedicated worktree.

4. **Own what you show**
   - Interactive lists show only “real Lettuce workspaces” (allowlist), not every worktree on disk.

5. **Fast default path**
   - `lets workspace <branch>` should “just work” and open a new tab + OpenCode when possible.

---

## 1. Deliverables

### Files / Layout
Create a dedicated repo for Lettuce (or a folder in an existing repo) containing:

```
lettuce/
  lets                  # executable entrypoint (shell script) OR a language-based CLI wrapper
  lib/
    common.sh
    git.sh
    registry.sh
    wezterm.sh
    ui_fzf.sh
    workspace.sh
    preview.sh
    doctor.sh
  docs/
    implementation_plan.md
  README.md
```

> v0 recommendation: **pure shell** (zsh/bash compatible) with small, testable helper modules.  
> Later: migrate to Go/Rust/Node once behaviors stabilize.

### State directory inside each target repo
In every repo you run lettuce in:

```
<repo>/
  .lettuce/
    workspaces.json
    preview.json
    locks/
```

### Worktree layout
```
<repo>/
  .worktrees/
    feat__url-validator/
    feat__company-settings/
  .lettuce/
  (repo root checkout)
```

Preview worktree (dedicated):
```
<repo>/
  .lettuce/
    preview/              # git worktree directory (runner)
```

---

## 2. CLI Surface Area (v0 final)

### Workspace
1) Create-or-open:
```
lets workspace <branch>
  [--base <branch>]
  [--graphite]
  [--name "<display name>"]
  [--no-launch]
  [--here | --tab]
  [--code | --opencode]
```

2) Interactive list/picker:
```
lets workspace list
  [--here | --tab]
  [--code | --opencode]
```

3) Remove:
```
lets workspace rm <branch> [--force]
```

### Preview
```
lets preview [<branch>] [--base <branch>]
lets preview reset [--base <branch>]
lets preview status
```

- If `<branch>` omitted: open selector (fzf) to choose a workspace branch.

### System
```
lets status
lets doctor
```

---

## 3. Implementation Architecture (modules & responsibilities)

### 3.1 `lib/common.sh`
Purpose: shared utilities and error handling.

Functions:
- `die "<msg>"`: print error and exit nonzero
- `info/warn/success`: consistent output
- `is_command <cmd>`: check dependencies
- `ensure_repo_root`: find repo root via `git rev-parse --show-toplevel`
- `normalize_branch_to_folder <branch>`: replace `/` with `__`
- `realpath_safe <path>`: resolve paths reliably

Why: keep behavior consistent, avoid copy/paste errors across commands.

---

### 3.2 `lib/git.sh`
Purpose: all git interactions in one place to keep correctness tight.

Functions:
- `git_root`: returns root
- `git_is_dirty <path>`: checks `git status --porcelain`
- `git_branch_exists_local <branch>`
- `git_branch_exists_remote <remote> <branch>`
- `git_fetch_base <remote> <base>` (best-effort)
- `git_worktree_add <wt_dir> <branch> <base_ref>`
- `git_worktree_remove <wt_dir> [--force]`
- `git_worktree_list_porcelain`: raw data
- `git_current_branch <path>`
- `git_checkout_branch_in_worktree <path> <branch>`
- `git_reset_hard <path> <ref>`
- `git_merge_noedit <path> <branch>`

Why: minimizes the chance of “one-off” git behavior differences, simplifies later testing.

---

### 3.3 `lib/registry.sh`
Purpose: record ownership and “fun names” (displayName) + support allowlisting.

Data model (workspaces.json):
```json
{
  "version": 1,
  "workspaces": {
    "feat/url-validator": {
      "branch": "feat/url-validator",
      "displayName": "Luke Skywalker",
      "folder": "feat__url-validator",
      "path": "/abs/path/to/repo/.worktrees/feat__url-validator",
      "base": "main",
      "createdAt": "2026-01-23T12:00:00-03:00"
    }
  }
}
```

preview.json:
```json
{
  "version": 1,
  "previewWorktreePath": "/abs/path/to/repo/.lettuce/preview",
  "previewBranch": "preview/run",
  "base": "main",
  "loadedBranch": "feat/url-validator",
  "updatedAt": "..."
}
```

Functions:
- `registry_init <root>`
- `registry_upsert_workspace <root> <branch> <displayName> <path> <base>`
- `registry_remove_workspace <root> <branch>`
- `registry_get_workspace <root> <branch>` (path/name/base)
- `registry_list_workspace_paths <root>` (allowlist)
- `registry_set_preview_state <root> ...`
- `registry_get_preview_state <root>`

Why: gives you a deterministic “truth” about which worktrees are yours, enables stable UI and future lifecycle operations.

---

### 3.4 `lib/wezterm.sh`
Purpose: optional WezTerm integration (spawn new tab + title).

Functions:
- `wezterm_is_available`: checks env `WEZTERM_PANE` and `wezterm` exists
- `wezterm_spawn_tab <cwd> [cmd...]`:
  - spawn new tab in cwd
  - capture returned pane-id if possible
  - return pane-id (or empty)
- `wezterm_set_tab_title <pane_id> <title>`:
  - set title for the new tab
  - fallback: if no pane_id, set current tab title

Title strategy:
- If displayName provided:
  - `"<displayName> — <branch>"`
- else:
  - `"<branch>"`

Why: makes parallel work visually manageable.

---

### 3.5 `lib/ui_fzf.sh`
Purpose: interactive selection UX.

Functions:
- `ui_require_fzf`
- `ui_pick_workspace <root> [--include-root] [--include-preview]`:
  - shows only allowlisted paths:
    - `$root/.worktrees/*`
    - `$root` (root)
    - preview worktree path (from registry or by inspecting worktrees)
  - display rows like:
    - `Luke Skywalker    feat/url-validator    .worktrees/feat__url-validator`
  - returns chosen branch + path

Why: consolidates all fzf UI logic and formatting.

---

### 3.6 `lib/workspace.sh`
Purpose: implement `lets workspace`, `lets workspace list`, `lets workspace rm`.

Key behaviors:

#### `lets workspace <branch>` (create-or-open)
Algorithm:
1. Determine repo root.
2. Parse flags: base, graphite, name, launch behavior, open behavior, editor choice.
3. Compute:
   - `folder = branch with / -> __`
   - `wt_dir = $root/.worktrees/$folder`
4. If `wt_dir` exists:
   - open it (tab/here) + launch tool unless `--no-launch`
   - ensure registry entry exists/updated
   - stop.
5. Safety checks:
   - root dirty? (optional strictness)  
     - recommended v0: if dirty, warn but do NOT modify root; creating a worktree from base ref is safe.
   - ensure `.worktrees` directory exists.
6. Branch creation strategy:
   - If `--graphite`:
     - require `gt`
     - run `gt create <branch>` from repo root
   - Else:
     - If local branch exists: do not create
     - Else create from `origin/<base>` if available else `<base>`
7. Worktree attach:
   - If local branch exists:
     - `git worktree add "$wt_dir" "$branch"`
   - Else:
     - `git worktree add "$wt_dir" -b "$branch" "$base_ref"`
8. Registry upsert:
   - displayName = provided name else branch
9. Open behavior:
   - default `--tab` when in WezTerm else `--here`
   - launch default OpenCode unless `--no-launch`
   - set tab title to displayName/branch
10. Print summary.

#### `lets workspace list` (interactive open)
1. Build allowlist from registry + filesystem:
   - all dirs under `$root/.worktrees/*`
   - add `$root`
   - add preview worktree path (registry or detect)
2. fzf selection
3. On Enter: open like workspace open:
   - new tab by default in WezTerm
   - default OpenCode unless overridden

#### `lets workspace rm`
Algorithm:
1. Find wt_dir based on branch name.
2. Confirm it exists (else error with tips).
3. If dirty and no `--force`: refuse with instructions.
4. `git worktree remove` (force if requested)
5. Registry remove.
6. Optionally delete branch:
   - safe default: `git branch -d <branch>` (only if merged)
   - if force: `git branch -D <branch>`

---

### 3.7 `lib/preview.sh`
Purpose: implement `lets preview`, `lets preview reset`, `lets preview status`.

Preview invariant:
- Preview is a **projection**: base + workspace branch
- Preview lives in a **dedicated worktree**: `$root/.lettuce/preview`
- Preview branch name: `preview/run`

#### Ensure preview worktree exists
Function: `preview_ensure_worktree <root> <base>`
- Create `.lettuce` dir if missing
- If preview worktree dir missing:
  - `git worktree add "$root/.lettuce/preview" -B "preview/run" "<base_ref>"`
- Record previewWorktreePath in registry

#### `lets preview [<branch>] [--base <base>]`
Algorithm:
1. If branch omitted:
   - open fzf selector (same allowlist) but only show real workspaces (not root)
2. Ensure preview worktree exists.
3. Safety:
   - if preview worktree dirty: refuse unless a future `--force` is introduced
4. Rebuild deterministically:
   - `git -C preview_wt checkout preview/run`
   - `git -C preview_wt reset --hard <base_ref>`
   - `git -C preview_wt merge --no-edit <branch>`
   - (if merge conflict: stop and instruct user; do not auto-resolve)
5. Update preview.json: base, loadedBranch, updatedAt
6. Print: loaded branch, preview path, preview/run commit hash

#### `lets preview reset`
- same, but no merge step (just reset to base)

#### `lets preview status`
- read registry preview.json if present
- show:
  - preview worktree path
  - base ref
  - loaded branch
  - current branch/commit in preview worktree
  - dirty/clean

---

### 3.8 `lib/doctor.sh`
Purpose: `lets doctor` and `lets status`.

`doctor` checks:
- inside a git repo
- git version compatible with worktrees
- `.worktrees/` existence (create if missing)
- fzf installed (optional: only required for list/interactive commands)
- wezterm available when `WEZTERM_PANE` set
- graphite `gt` available when `--graphite` used
- registry sanity: paths exist, branches exist

`status`:
- list all lettuce workspaces (from registry + filesystem)
- mark each as:
  - exists / missing
  - clean / dirty
  - current branch/commit
- show preview status summary

---

## 4. Entry point `lets` (command router)

### Approach
Implement a small router that dispatches subcommands to module functions.

Example parsing:
- `lets workspace ...`
- `lets preview ...`
- `lets status`
- `lets doctor`

The router should:
- show help if unknown command
- provide `lets --help` and `lets workspace --help`

---

## 5. Key edge cases to handle in v0

### Workspace creation
- Branch already exists locally:
  - attach worktree instead of `-b` creation.
- Base ref may not exist on origin:
  - attempt `origin/<base>`, else `<base>`, else error.
- Worktree path already exists but not registered:
  - upsert registry from reality.

### Preview
- Preview worktree missing:
  - create it once; never touch root branch.
- Merge conflicts:
  - stop, explain conflict exists in preview worktree, user can inspect/resolution or reset.

### Interactive list
- Repo has no workspaces:
  - show friendly message: “No Lettuce workspaces found; create one with `lets workspace <branch>`”.

---

## 6. WezTerm integration details (v0)

### Default behavior rules
- If inside WezTerm (`WEZTERM_PANE` set) and `wezterm` CLI exists:
  - default open mode = `--tab`
- Else:
  - default open mode = `--here`

### Tab title
- Set title after spawning:
  - Title = displayName + branch (if displayName != branch)
  - Else = branch only

### Commands to launch
- Default launch is OpenCode (`opencode`)
- Optional `--code` launches VSCode: `code .`

If neither is requested and `--no-launch` is set:
- spawn tab with a shell at the workspace cwd.

---

## 7. Registry vs filesystem (authoritative source)

For v0:
- The filesystem defines truth for actual directories.
- The registry defines:
  - which ones are “ours”
  - display names
  - preview state

When mismatched:
- Prefer to **repair registry** rather than refuse.
- Example: directory exists but not in registry → add it with displayName = branch.

---

## 8. Testing strategy (v0)

Since this is shell:
- Use a temporary git repo in `/tmp` (or similar) and run:
  - `lets workspace feat/a`
  - verify `.worktrees/feat__a` exists and on branch
  - `lets preview feat/a` loads projection in `.lettuce/preview`
  - `lets workspace rm feat/a` removes worktree
- Add “dry-run” logs for debugging (optional flag later).
- Validate idempotency by running same command twice.

---

## 9. Milestones (build order)

### Milestone 1 — Skeleton + router
- Create repo, add `lets`, basic routing, help output.

### Milestone 2 — Git helpers
- Implement `git.sh` primitives and verify they work in a sample repo.

### Milestone 3 — Registry
- Implement `.lettuce/workspaces.json` read/write/upsert/remove.
- Implement basic `status`.

### Milestone 4 — `workspace` create-or-open
- Worktree creation paths (git + graphite).
- Default open behavior.

### Milestone 5 — WezTerm spawn + tab titles
- Implement spawn, capture pane id, set title.

### Milestone 6 — `workspace list` interactive
- Implement allowlist + fzf selection + open behavior.

### Milestone 7 — Preview dedicated worktree
- Implement preview worktree creation.
- Implement `lets preview` / reset / status.

### Milestone 8 — Removal + doctor
- Implement safe removal and `doctor`.

---

## 10. Definition of Done (v0)

v0 is complete when:
1. You can create multiple workspaces in parallel without conflicts.
2. `lets workspace list` shows only lettuce-owned workspaces and opens the selection.
3. `lets preview <branch>` deterministically rebuilds preview in a dedicated worktree.
4. Root checkout is never switched by Lettuce.
5. `lets workspace rm` safely cleans up without leaving broken worktree references.
6. WezTerm tabs are spawned and titled by branch/display name when available.
7. Registry stays consistent and can be repaired automatically when partially missing.

---

## 11. Installation Strategy (v0)

Lettuce v0 must **not** require pasting large code blocks into `.zshrc`. Installation should feel like a real tool while remaining extremely simple.

### Target environment
- macOS
- Intel (2019 MacBook Pro, x86_64)
- zsh
- Standard PATH includes: `/usr/local/bin`

### Canonical install method (recommended)

**Model:** single executable + symlink into PATH

#### Layout
- Lettuce repo cloned to a stable location, e.g.:
  ```
  ~/src/lettuce/
    lets        # executable CLI entrypoint
    lib/
    docs/
  ```

#### Install steps
```bash
git clone <lettuce-repo-url> ~/src/lettuce
chmod +x ~/src/lettuce/lets
ln -sf ~/src/lettuce/lets /usr/local/bin/lets
```

This ensures:
- no `.zshrc` modifications required
- updates via `git pull`
- uninstall via `rm /usr/local/bin/lets`
- shell startup remains fast

### Optional installer script (recommended)
Provide a small `install.sh` in the repo root.

Responsibilities:
- detect OS (macOS only for v0)
- detect writable PATH dir in priority order:
  1. `/usr/local/bin`
  2. `$HOME/bin`
- create symlink to `lets`
- print confirmation and usage hints

This avoids “copy-paste commands” while staying transparent.

### Explicit non-goals for v0
- Homebrew formula
- npm / pip / cargo installs
- background services or daemons

---

## 12. Documentation Requirements (v0)

Documentation is **part of the feature set**, not optional.

### Required docs

#### 1) README.md (repo root)
Must include:
- What Lettuce is (one-paragraph, confident positioning)
- Core concepts:
  - workspace
  - preview (projection, not ownership)
  - registry
- Installation instructions (Intel macOS)
- Quick start (5 commands or fewer)
- Mental model diagram (ASCII acceptable)
- Safety guarantees (what Lettuce will never do)
- Known limitations (v0 honesty)
- Roadmap (v0.1 / v0.2)

#### 2) `docs/implementation_plan.md`
- This document
- Kept in sync with actual behavior
- Acts as the source of truth for invariants

#### 3) Command-level help
Every command must support:
```bash
lets --help
lets workspace --help
lets preview --help
```

Help text should:
- explain defaults
- explain destructive behavior clearly
- show examples

### Documentation tone
- calm
- precise
- non-marketing
- engineering-first

The goal is trust, not hype.

---

## 11. Installation & Distribution (v0)

### Goals
- **No long `.zshrc` pastes**
- **Feels like a real tool**
- **One-command install**
- **Easy to share with teammates**
- **No heavy packaging yet (Homebrew/npm/etc.)**

The guiding principle:  
> *Lettuce is a normal executable on your PATH.*

---

### 11.1 Primary install method (recommended for v0)
**Single executable + symlink into PATH**

This works on:
- macOS (Intel + Apple Silicon)
- Linux
- WSL (Windows)

#### Canonical repo layout
```
lettuce/
  lets            # executable entrypoint
  lib/
  docs/
  install.sh
```

The `lets` file must:
- have a proper shebang (`#!/usr/bin/env bash` or `zsh`)
- be marked executable (`chmod +x lets`)

---

### 11.2 macOS installation

#### macOS Intel (2019 MacBook Pro – user’s machine)
Default writable PATH location:
- `/usr/local/bin`

```bash
git clone <lettuce-repo-url> ~/src/lettuce
cd ~/src/lettuce
chmod +x lets
ln -sf "$(pwd)/lets" /usr/local/bin/lets
```

Verify:
```bash
lets --help
```

#### macOS Apple Silicon
Default writable PATH location:
- `/opt/homebrew/bin`

```bash
git clone <lettuce-repo-url> ~/src/lettuce
cd ~/src/lettuce
chmod +x lets
ln -sf "$(pwd)/lets" /opt/homebrew/bin/lets
```

---

### 11.3 Linux installation
Most Linux distros support:
- `/usr/local/bin`
- or `~/bin` (if on PATH)

```bash
git clone <lettuce-repo-url> ~/lettuce
cd ~/lettuce
chmod +x lets
sudo ln -sf "$(pwd)/lets" /usr/local/bin/lets
```

or without sudo:
```bash
mkdir -p ~/bin
ln -sf "$(pwd)/lets" ~/bin/lets
```

Ensure `~/bin` is on PATH.

---

### 11.4 Windows installation (WSL recommended)
Lettuce v0 officially supports **Windows via WSL**.

Steps:
1. Install WSL2
2. Install a Linux distro (Ubuntu recommended)
3. Install git + fzf inside WSL
4. Follow **Linux installation steps** above

Native PowerShell/CMD support is **out of scope for v0**.

---

### 11.5 `install.sh` helper (optional but recommended)

Ship a simple installer script:

```bash
./install.sh
```

Responsibilities:
- Detect OS (macOS Intel / Apple Silicon / Linux)
- Detect writable PATH directory
- Create symlink to `lets`
- Print success message and next steps

This avoids users copying commands manually.

---

### 11.6 Updating Lettuce
Since `lets` is a symlink:
```bash
cd ~/src/lettuce
git pull
```

No reinstall required.

---

### 11.7 Uninstalling
```bash
rm $(which lets)
rm -rf ~/src/lettuce
```

---

## 12. Documentation Requirements (non-optional)

### 12.1 README.md (top-level)
The README must include:

1. **What is Lettuce?**
   - One-paragraph explanation
   - Emphasize: local-first, git-backed, deterministic preview

2. **Core concepts**
   - Workspace
   - Preview
   - Registry
   - Worktree isolation

3. **Quick start (under 2 minutes)**
```bash
git clone <repo>
cd lettuce
./install.sh
cd your-project
lets workspace feat/example
```

4. **Command overview**
   - workspace
   - preview
   - status
   - doctor

5. **Mental model**
   - One workspace = one branch = one worktree
   - Preview is projection, not ownership
   - Root checkout never moves

---

### 12.2 Docs folder
`docs/` should contain:

- `implementation_plan.md` (this file)
- `architecture.md`
- `design_principles.md`
- `faq.md`
- `troubleshooting.md`

---

### 12.3 Inline help
Every command must support:
```bash
lets --help
lets workspace --help
lets preview --help
```

Help output should:
- explain defaults
- explain tab behavior
- explain safety guarantees

---

## 13. Definition of Done (installation + docs)

v0 is **not complete** unless:
- Installation works on:
  - macOS Intel
  - macOS Apple Silicon
  - Linux
  - WSL
- No `.zshrc` modifications required
- README can onboard a new dev in < 2 minutes
- Commands are discoverable via `--help`
- Team members can install without shell expertise
