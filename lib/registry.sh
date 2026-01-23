#!/usr/bin/env bash
set -euo pipefail

registry_init() {
  local root="$1"
  mkdir -p "${root}/.lettuce"
  if [[ ! -f "${root}/.lettuce/workspaces.json" ]]; then
    cat >"${root}/.lettuce/workspaces.json" <<'EOF'
{
  "version": 1,
  "workspaces": {}
}
EOF
  fi
}

registry_preview_init() {
  local root="$1"
  mkdir -p "${root}/.lettuce"
  if [[ ! -f "${root}/.lettuce/preview.json" ]]; then
    cat >"${root}/.lettuce/preview.json" <<'EOF'
{
  "version": 1,
  "previewWorktreePath": "",
  "previewBranch": "preview/run",
  "base": "",
  "loadedBranch": "",
  "updatedAt": ""
}
EOF
  fi
}

registry_upsert_workspace() {
  local root="$1"
  local branch="$2"
  local display_name="$3"
  local path="$4"
  local base="$5"
  registry_init "$root"
  python3 - <<'PY' "$root" "$branch" "$display_name" "$path" "$base"
import json
import sys
from datetime import datetime, timezone

root, branch, display_name, path, base = sys.argv[1:6]
ws_path = f"{root}/.lettuce/workspaces.json"
with open(ws_path, "r", encoding="utf-8") as f:
    data = json.load(f)
data.setdefault("version", 1)
workspaces = data.setdefault("workspaces", {})
workspaces[branch] = {
    "branch": branch,
    "displayName": display_name,
    "folder": branch.replace("/", "__"),
    "path": path,
    "base": base,
    "createdAt": workspaces.get(branch, {}).get("createdAt")
        or datetime.now(timezone.utc).isoformat(),
}
with open(ws_path, "w", encoding="utf-8") as f:
    json.dump(data, f, indent=2, sort_keys=True)
    f.write("\n")
PY
}

registry_remove_workspace() {
  local root="$1"
  local branch="$2"
  registry_init "$root"
  python3 - <<'PY' "$root" "$branch"
import json
import sys

root, branch = sys.argv[1:3]
ws_path = f"{root}/.lettuce/workspaces.json"
with open(ws_path, "r", encoding="utf-8") as f:
    data = json.load(f)
workspaces = data.get("workspaces", {})
workspaces.pop(branch, None)
with open(ws_path, "w", encoding="utf-8") as f:
    json.dump(data, f, indent=2, sort_keys=True)
    f.write("\n")
PY
}

registry_get_workspace_field() {
  local root="$1"
  local branch="$2"
  local field="$3"
  registry_init "$root"
  python3 - <<'PY' "$root" "$branch" "$field"
import json
import sys

root, branch, field = sys.argv[1:4]
ws_path = f"{root}/.lettuce/workspaces.json"
with open(ws_path, "r", encoding="utf-8") as f:
    data = json.load(f)
workspace = data.get("workspaces", {}).get(branch)
if workspace is None:
    sys.exit(1)
value = workspace.get(field, "")
if value is None:
    value = ""
print(value)
PY
}

registry_list_workspaces_tsv() {
  local root="$1"
  registry_init "$root"
  python3 - <<'PY' "$root"
import json
import sys

root = sys.argv[1]
ws_path = f"{root}/.lettuce/workspaces.json"
with open(ws_path, "r", encoding="utf-8") as f:
    data = json.load(f)
for branch, ws in sorted(data.get("workspaces", {}).items()):
    display = ws.get("displayName") or branch
    path = ws.get("path") or ""
    base = ws.get("base") or ""
    print(f"{branch}\t{display}\t{path}\t{base}")
PY
}

registry_set_preview_state() {
  local root="$1"
  local preview_path="$2"
  local base="$3"
  local loaded_branch="$4"
  registry_preview_init "$root"
  python3 - <<'PY' "$root" "$preview_path" "$base" "$loaded_branch"
import json
import sys
from datetime import datetime, timezone

root, preview_path, base, loaded_branch = sys.argv[1:5]
state_path = f"{root}/.lettuce/preview.json"
with open(state_path, "r", encoding="utf-8") as f:
    data = json.load(f)
data["previewWorktreePath"] = preview_path
data["previewBranch"] = data.get("previewBranch") or "preview/run"
data["base"] = base
data["loadedBranch"] = loaded_branch
data["updatedAt"] = datetime.now(timezone.utc).isoformat()
with open(state_path, "w", encoding="utf-8") as f:
    json.dump(data, f, indent=2, sort_keys=True)
    f.write("\n")
PY
}

registry_get_preview_field() {
  local root="$1"
  local field="$2"
  registry_preview_init "$root"
  python3 - <<'PY' "$root" "$field"
import json
import sys

root, field = sys.argv[1:3]
state_path = f"{root}/.lettuce/preview.json"
with open(state_path, "r", encoding="utf-8") as f:
    data = json.load(f)
value = data.get(field, "")
if value is None:
    value = ""
print(value)
PY
}
