#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

detect_path_dir() {
  local candidate
  for candidate in "/usr/local/bin" "/opt/homebrew/bin" "${HOME}/bin"; do
    if [[ -d "$candidate" && -w "$candidate" ]]; then
      echo "$candidate"
      return
    fi
  done
  if [[ ! -d "${HOME}/bin" ]]; then
    mkdir -p "${HOME}/bin"
    echo "${HOME}/bin"
    return
  fi
  echo ""
}

os="$(uname -s)"
case "$os" in
  Darwin|Linux)
    ;;
  *)
    echo "Unsupported OS: ${os}. Use WSL or a Unix-like environment." >&2
    exit 1
    ;;
esac

target_dir="$(detect_path_dir)"
if [[ -z "$target_dir" ]]; then
  echo "No writable PATH directory found. Create ~/bin and ensure it's on PATH." >&2
  exit 1
fi

chmod +x "${SCRIPT_DIR}/lets"
ln -sf "${SCRIPT_DIR}/lets" "${target_dir}/lets"

echo "Lettuce installed to ${target_dir}/lets"
echo "Try: lets --help"
