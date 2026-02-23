#!/bin/bash
set -euo pipefail

# Interactive Big Folder Explorer (macOS)
# Usage:
#   ./large-folder-finder.sh [start_path] [depth]
# Examples:
#   ./large-folder-finder.sh ~ 1
#   ./large-folder-finder.sh /Volumes 1

START_PATH="${1:-$HOME}"
DEPTH="${2:-1}"          # du depth for listing (1 = immediate children)
TOP_N="${TOP_N:-25}"     # how many entries to display
FILES_N="${FILES_N:-20}" # how many big files to show in [F]
LOGFILE="${LOGFILE:-large-folder-finder.log}"

# Normalize tilde
START_PATH="${START_PATH/#\~/$HOME}"

# Track navigation
declare -a STACK=()
CURRENT="$START_PATH"

# Basic checks
if [[ ! -d "$CURRENT" ]]; then
  echo "Error: '$CURRENT' is not a directory."
  exit 1
fi

touch "$LOGFILE" 2>/dev/null || true

log() {
  # shellcheck disable=SC2145
  echo "[$(date '+%Y-%m-%d %H:%M:%S')] $*" | tee -a "$LOGFILE" >/dev/null
}

hr() { echo "------------------------------------------------------------"; }

human_pwd() {
  # shorter display for home
  echo "${CURRENT/#$HOME/~}"
}

# macOS du uses -d, GNU uses --max-depth; macOS is -d
list_folders() {
  local path="$1"
  local depth="$2"
  # du output includes the path itself; we want children only at depth 1
  # We'll list immediate children by using du -d 1 and then removing the first line (the total for the folder itself)
  # Then sort desc and take TOP_N
  du -h -d "$depth" "$path" 2>/dev/null \
    | sort -hr \
    | awk -v base="$path" '
        BEGIN { }
        { 
          # skip the root line (exact match)
          if ($2 == base) next
          print
        }' \
    | head -n "$TOP_N"
}

# For "big files in current directory tree", limit depth by using find in CURRENT only
list_big_files() {
  local path="$1"
  # Note: this scans recursively and can be slower on huge trees.
  # Limit by excluding obvious system dirs when starting at /, user can choose start_path=~
  find "$path" -type f 2>/dev/null -print0 \
    | xargs -0 du -h 2>/dev/null \
    | sort -hr \
    | head -n "$FILES_N"
}

# Render menu and capture mapping of choice -> folder
render_menu() {
  local output
  output="$(list_folders "$CURRENT" 1)"

  hr
  echo "📦 Big Folder Explorer (macOS)"
  echo "📍 Location: $(human_pwd)"
  echo "📝 Log: $LOGFILE"
  hr

  if [[ -z "$output" ]]; then
    echo "(No subfolders found or permission denied for subfolders here.)"
    echo
    echo "[B] Back   [R] Refresh   [F] Big Files   [Q] Quit"
    echo
    return 0
  fi

  # Build arrays of sizes/paths
  mapfile -t LINES <<< "$output"

  # Print numbered list
  for i in "${!LINES[@]}"; do
    # format: "<size>\t<path>"
    size="$(echo "${LINES[$i]}" | awk '{print $1}')"
    path="$(echo "${LINES[$i]}" | awk '{ $1=""; sub(/^ /,""); print }')"
    # show only folder name (and keep full path in mapping)
    name="$(basename "$path")"
    printf "%2d) %-8s  %s\n" "$((i+1))" "$size" "$name"
  done

  echo
  echo "Choose a number to drill in."
  echo "[B] Back   [R] Refresh   [F] Big Files   [Q] Quit"
  echo
}

# Main loop
log "Started. start_path='$START_PATH'"

while true; do
  render_menu

  read -r -p "> " choice || true
  choice="${choice:-}"
  choice_upper="$(echo "$choice" | tr '[:lower:]' '[:upper:]')"

  case "$choice_upper" in
    Q)
      log "Quit at '$CURRENT'"
      echo "Bye."
      exit 0
      ;;
    R)
      log "Refresh at '$CURRENT'"
      continue
      ;;
    B)
      if ((${#STACK[@]} == 0)); then
        echo "Already at start path."
        continue
      fi
      CURRENT="${STACK[-1]}"
      unset 'STACK[-1]'
      log "Back to '$CURRENT'"
      continue
      ;;
    F)
      hr
      echo "📄 Biggest files under: $(human_pwd) (top $FILES_N)"
      hr
      log "Big files requested at '$CURRENT'"
      list_big_files "$CURRENT" | tee -a "$LOGFILE" || true
      echo
      ;;
    *)
      # Number selection?
      if [[ "$choice" =~ ^[0-9]+$ ]]; then
        idx=$((choice-1))
        # Recompute current list so it matches what user saw
        output="$(list_folders "$CURRENT" 1)"
        mapfile -t LINES <<< "$output"

        if (( idx < 0 || idx >= ${#LINES[@]} )); then
          echo "Invalid selection."
          continue
        fi

        selected_path="$(echo "${LINES[$idx]}" | awk '{ $1=""; sub(/^ /,""); print }')"
        if [[ ! -d "$selected_path" ]]; then
          echo "Selection is not a folder (or no access)."
          continue
        fi

        STACK+=("$CURRENT")
        CURRENT="$selected_path"
        log "Drill into '$CURRENT'"
      else
        echo "Invalid input. Enter a number, or B/R/F/Q."
      fi
      ;;
  esac
done