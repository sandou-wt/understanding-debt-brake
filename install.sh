#!/usr/bin/env bash
# understanding-debt-brake installer
# Compatible with macOS default bash 3.2 and Linux bash.
# Usage:
#   curl -fsSL https://raw.githubusercontent.com/sandou-wt/understanding-debt-brake/main/install.sh | bash
#   ./install.sh [--claude] [--codex] [--cursor] [--project] [--all] [--uninstall]

set -eu
# pipefail exists in bash 3.2
set -o pipefail 2>/dev/null || true

SKILL_NAME="understanding-debt-brake"
MARKER_START="<!-- understanding-debt-brake:start -->"
MARKER_END="<!-- understanding-debt-brake:end -->"
DEFAULT_RAW_BASE="https://raw.githubusercontent.com/sandou-wt/understanding-debt-brake/main"
RAW_BASE="${BRAKE_RAW_BASE:-$DEFAULT_RAW_BASE}"

DO_CLAUDE=0
DO_CODEX=0
DO_CURSOR=0
DO_PROJECT=0
DO_ALL=0
DO_UNINSTALL=0
EXPLICIT_TARGET=0

SUMMARY=""

usage() {
  cat <<'EOF'
Install understanding-debt-brake for Claude Code, Codex, and Cursor.

  ./install.sh                 Auto-detect installed tools
  ./install.sh --claude        Install for Claude Code
  ./install.sh --codex         Install for Codex
  ./install.sh --cursor        Install for Cursor (user-level)
  ./install.sh --project       Write .cursor/rules in the current directory
  ./install.sh --all           Install Claude + Codex + Cursor (user-level)
  ./install.sh --uninstall     Remove skill files, rules, and hook blocks

Environment:
  BRAKE_RAW_BASE   Override raw file base URL (for testing)
  HOME             Target home directory
EOF
}

die() {
  printf 'error: %s\n' "$1" >&2
  exit 1
}

note() {
  SUMMARY="${SUMMARY}$1
"
}

have_cmd() {
  command -v "$1" >/dev/null 2>&1
}

# Resolve directory of this script when run as a file. Empty when piped.
script_dir() {
  src="${BASH_SOURCE[0]:-}"
  if [ -n "$src" ] && [ -f "$src" ]; then
    (CDPATH= cd "$(dirname "$src")" && pwd)
  else
    printf ''
  fi
}

fetch_to() {
  url="$1"
  dest="$2"
  if have_cmd curl; then
    curl -fsSL "$url" -o "$dest"
  elif have_cmd wget; then
    wget -q -O "$dest" "$url"
  else
    die "need curl or wget to download $url"
  fi
}

# Write the 5-line hook body (no markers) to stdout.
hook_body() {
  cat <<'EOF'
对话协作中（写代码、做产品、写内容、学新领域），若命中以下任一信号且不属于「验证期 MVP / 赶时间先跑通」，立即按 `understanding-debt-brake` Skill 给出 3 行内轻刹车提醒，不阻塞交付：
1) 用户连续 2 轮只表达「感觉不对」但说不出具体修改点；
2) 同一卡点连改 2 轮以上仍在打补丁或改东坏西；
3) 准备把试水产物转成长期复用、打包成 Skill 或交付真实用户付费。
每个实质任务最多提醒 1 次；用户选择放行后不再重复打断。
EOF
}

# Write the marked hook block (markers + 5-line hook) to stdout.
hook_block() {
  printf '%s\n' "$MARKER_START"
  hook_body
  printf '%s\n' "$MARKER_END"
}

cursor_mdc() {
  cat <<'EOF'
---
description: 在 AI 协作出现理解债务信号时主动给出轻刹车提醒。验证期 MVP 与一次性任务不触发。
alwaysApply: true
---

EOF
  hook_body
}

ensure_trailing_newline() {
  file="$1"
  if [ -f "$file" ] && [ -s "$file" ]; then
    # Command substitution strips trailing newlines, so count lines from the last byte.
    if [ "$(tail -c 1 "$file" | wc -l | tr -d '[:space:]')" -eq 0 ]; then
      printf '\n' >> "$file"
    fi
  fi
}

count_marker() {
  file="$1"
  marker="$2"
  if [ ! -f "$file" ]; then
    printf '0'
    return
  fi
  # grep -c exits 1 when no match; keep going under set -e
  n=$(grep -c -F -x "$marker" "$file" 2>/dev/null) || n=0
  printf '%s' "$n"
}

# Replace an existing marked block in place. File must already contain one pair.
replace_block() {
  file="$1"
  blockfile="$2"
  tmp="${file}.udb.tmp.$$"
  awk -v start="$MARKER_START" -v end="$MARKER_END" -v blockfile="$blockfile" '
    BEGIN {
      while ((getline line < blockfile) > 0) {
        block = block line "\n"
      }
      close(blockfile)
    }
    $0 == start {
      printf "%s", block
      skip = 1
      next
    }
    skip && $0 == end {
      skip = 0
      next
    }
    !skip { print }
  ' "$file" > "$tmp"
  mv "$tmp" "$file"
}

# Strip only the marked block. Leaves all other lines unchanged.
strip_block() {
  file="$1"
  tmp="${file}.udb.tmp.$$"
  awk -v start="$MARKER_START" -v end="$MARKER_END" '
    $0 == start { skip = 1; next }
    skip && $0 == end { skip = 0; next }
    !skip { print }
  ' "$file" > "$tmp"
  mv "$tmp" "$file"
}

upsert_hook_file() {
  file="$1"
  dir=$(dirname "$file")
  mkdir -p "$dir"

  blockfile=$(mktemp "${TMPDIR:-/tmp}/udb-block.XXXXXX")
  hook_block > "$blockfile"

  if [ ! -f "$file" ]; then
    cat "$blockfile" > "$file"
    rm -f "$blockfile"
    note "created  $file"
    return
  fi

  starts=$(count_marker "$file" "$MARKER_START")
  ends=$(count_marker "$file" "$MARKER_END")
  # grep -c can print "0\n0" on some greps when combined with || ; normalize
  starts=$(printf '%s' "$starts" | tr -d '[:space:]')
  ends=$(printf '%s' "$ends" | tr -d '[:space:]')
  [ -n "$starts" ] || starts=0
  [ -n "$ends" ] || ends=0

  if [ "$starts" -gt 1 ] || [ "$ends" -gt 1 ]; then
    rm -f "$blockfile"
    die "$file has duplicate understanding-debt-brake markers; refuse to edit"
  fi
  if [ "$starts" -ne "$ends" ]; then
    rm -f "$blockfile"
    die "$file has an unmatched understanding-debt-brake marker; refuse to edit"
  fi

  if [ "$starts" -eq 1 ]; then
    replace_block "$file" "$blockfile"
    rm -f "$blockfile"
    note "updated  $file"
    return
  fi

  ensure_trailing_newline "$file"
  cat "$blockfile" >> "$file"
  rm -f "$blockfile"
  note "updated  $file"
}

remove_hook_file() {
  file="$1"
  if [ ! -f "$file" ]; then
    return
  fi
  starts=$(count_marker "$file" "$MARKER_START")
  starts=$(printf '%s' "$starts" | tr -d '[:space:]')
  [ -n "$starts" ] || starts=0
  if [ "$starts" -eq 0 ]; then
    return
  fi
  strip_block "$file"
  note "updated  $file (removed hook block)"
}

write_file() {
  dest="$1"
  src="$2"
  dir=$(dirname "$dest")
  mkdir -p "$dir"
  if [ -f "$dest" ] && cmp -s "$src" "$dest"; then
    note "unchanged  $dest"
    return
  fi
  if [ -f "$dest" ]; then
    cp "$src" "$dest"
    note "updated  $dest"
  else
    cp "$src" "$dest"
    note "created  $dest"
  fi
}

write_text_file() {
  dest="$1"
  tmp=$(mktemp "${TMPDIR:-/tmp}/udb-text.XXXXXX")
  cat > "$tmp"
  write_file "$dest" "$tmp"
  rm -f "$tmp"
}

remove_path() {
  path="$1"
  if [ -e "$path" ] || [ -L "$path" ]; then
    rm -rf "$path"
    note "removed  $path"
  fi
}

install_skill_to() {
  dest_dir="$1"
  skill_src="$2"
  write_file "$dest_dir/SKILL.md" "$skill_src"
}

prepare_skill_src() {
  SKILL_SRC=""
  SKILL_TMP=""
  sdir=$(script_dir)
  if [ -n "$sdir" ] && [ -f "$sdir/SKILL.md" ]; then
    SKILL_SRC="$sdir/SKILL.md"
    return
  fi
  SKILL_TMP=$(mktemp "${TMPDIR:-/tmp}/udb-skill.XXXXXX")
  fetch_to "$RAW_BASE/SKILL.md" "$SKILL_TMP"
  if [ ! -s "$SKILL_TMP" ]; then
    rm -f "$SKILL_TMP"
    die "downloaded SKILL.md is empty"
  fi
  SKILL_SRC="$SKILL_TMP"
}

cleanup() {
  if [ -n "${SKILL_TMP:-}" ] && [ -f "$SKILL_TMP" ]; then
    rm -f "$SKILL_TMP"
  fi
}

detect_targets() {
  if [ "$EXPLICIT_TARGET" -eq 1 ]; then
    if [ "$DO_ALL" -eq 1 ]; then
      DO_CLAUDE=1
      DO_CODEX=1
      DO_CURSOR=1
    fi
    return
  fi

  if [ "$DO_UNINSTALL" -eq 1 ]; then
    # Uninstall from every known location unless the user named targets.
    DO_CLAUDE=1
    DO_CODEX=1
    DO_CURSOR=1
    DO_PROJECT=1
    return
  fi

  [ -d "$HOME/.claude" ] && DO_CLAUDE=1
  [ -d "$HOME/.codex" ] && DO_CODEX=1
  [ -d "$HOME/.cursor" ] && DO_CURSOR=1

  if [ "$DO_CLAUDE" -eq 0 ] && [ "$DO_CODEX" -eq 0 ] && [ "$DO_CURSOR" -eq 0 ]; then
    die "no Claude (~/.claude), Codex (~/.codex), or Cursor (~/.cursor) directory found. Re-run with --claude, --codex, --cursor, --project, or --all."
  fi
}

install_claude() {
  skill_src="$1"
  install_skill_to "$HOME/.claude/skills/$SKILL_NAME" "$skill_src"
  upsert_hook_file "$HOME/.claude/CLAUDE.md"
}

install_codex() {
  skill_src="$1"
  install_skill_to "$HOME/.codex/skills/$SKILL_NAME" "$skill_src"
  upsert_hook_file "$HOME/.codex/AGENTS.md"
}

install_cursor() {
  skill_src="$1"
  install_skill_to "$HOME/.cursor/skills/$SKILL_NAME" "$skill_src"
  cursor_mdc | write_text_file "$HOME/.cursor/rules/$SKILL_NAME.mdc"
}

install_project() {
  cursor_mdc | write_text_file "$(pwd)/.cursor/rules/$SKILL_NAME.mdc"
}

uninstall_claude() {
  remove_path "$HOME/.claude/skills/$SKILL_NAME"
  remove_hook_file "$HOME/.claude/CLAUDE.md"
}

uninstall_codex() {
  remove_path "$HOME/.codex/skills/$SKILL_NAME"
  remove_hook_file "$HOME/.codex/AGENTS.md"
}

uninstall_cursor() {
  remove_path "$HOME/.cursor/skills/$SKILL_NAME"
  remove_path "$HOME/.cursor/rules/$SKILL_NAME.mdc"
}

uninstall_project() {
  remove_path "$(pwd)/.cursor/rules/$SKILL_NAME.mdc"
}

# --- parse args ---
while [ $# -gt 0 ]; do
  case "$1" in
    --claude) DO_CLAUDE=1; EXPLICIT_TARGET=1 ;;
    --codex) DO_CODEX=1; EXPLICIT_TARGET=1 ;;
    --cursor) DO_CURSOR=1; EXPLICIT_TARGET=1 ;;
    --project) DO_PROJECT=1; EXPLICIT_TARGET=1 ;;
    --all) DO_ALL=1; EXPLICIT_TARGET=1 ;;
    --uninstall) DO_UNINSTALL=1 ;;
    -h|--help) usage; exit 0 ;;
    *) die "unknown option: $1 (try --help)" ;;
  esac
  shift
done

[ -n "${HOME:-}" ] || die "HOME is not set"

detect_targets

trap cleanup EXIT

if [ "$DO_UNINSTALL" -eq 1 ]; then
  [ "$DO_CLAUDE" -eq 1 ] && uninstall_claude
  [ "$DO_CODEX" -eq 1 ] && uninstall_codex
  [ "$DO_CURSOR" -eq 1 ] && uninstall_cursor
  [ "$DO_PROJECT" -eq 1 ] && uninstall_project
else
  prepare_skill_src
  [ "$DO_CLAUDE" -eq 1 ] && install_claude "$SKILL_SRC"
  [ "$DO_CODEX" -eq 1 ] && install_codex "$SKILL_SRC"
  [ "$DO_CURSOR" -eq 1 ] && install_cursor "$SKILL_SRC"
  [ "$DO_PROJECT" -eq 1 ] && install_project
fi

if [ -z "$SUMMARY" ]; then
  printf 'nothing to do\n'
else
  printf 'understanding-debt-brake\n'
  printf '%s' "$SUMMARY"
fi
