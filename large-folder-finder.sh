#!/bin/bash
set -uo pipefail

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
STACK=()
LINES=()
CURRENT="$START_PATH"

# Basic checks
if [[ ! -d "$CURRENT" ]]; then
  echo "Error: '$CURRENT' is not a directory."
  exit 1
fi

touch "$LOGFILE" 2>/dev/null || true

log() {
  echo "[$(date '+%Y-%m-%d %H:%M:%S')] $*" >> "$LOGFILE"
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
  # du output includes the path itself; filter it out with tab-aware awk
  du -h -d "$depth" "$path" 2>/dev/null \
    | sort -hr \
    | awk -F'\t' -v base="$path" '$2 != base { print }' \
    | head -n "$TOP_N"
}

# For "big files in current directory tree"
list_big_files() {
  local path="$1"
  find "$path" -type f 2>/dev/null -print0 \
    | xargs -0 du -h 2>/dev/null \
    | sort -hr \
    | head -n "$FILES_N"
}

# Render menu and populate global LINES array
render_menu() {
  local output i size path name

  printf 'Scanning %s ...' "$(human_pwd)"
  output="$(list_folders "$CURRENT" 1)"

  clear
  hr
  echo "📦 Big Folder Explorer (macOS)"
  echo "📍 Location: $(human_pwd)"
  echo "📝 Log: $LOGFILE"
  hr

  if [[ -z "$output" ]]; then
    LINES=()
    echo "(No subfolders found or permission denied for subfolders here.)"
    echo
    echo "[B] Back   [R] Refresh   [F] Big Files   [Q] Quit"
    echo
    return 0
  fi

  # Build global LINES array (bash 3.2-compatible replacement for mapfile)
  LINES=()
  while IFS= read -r line; do
    LINES+=("$line")
  done <<< "$output"

  # Print numbered list and log it
  log "Listing $(human_pwd):"
  for i in "${!LINES[@]}"; do
    size="$(printf '%s' "${LINES[$i]}" | awk -F'\t' '{print $1}')"
    path="$(printf '%s' "${LINES[$i]}" | awk -F'\t' '{print $2}')"
    name="$(basename "$path")"
    printf "%2d) %-8s  %s\n" "$((i+1))" "$size" "$name"
    log "  $((i+1))) $size  $path"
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
  choice_upper="$(printf '%s' "$choice" | tr '[:lower:]' '[:upper:]')"

  case "$choice_upper" in
    Q)
      log "Quit at '$CURRENT'"
      echo "Bye."
      exit 0
      ;;
    R)
      log "Refresh at '$CURRENT'"
      ;;
    B)
      if (( ${#STACK[@]} == 0 )); then
        echo "Already at start path."
        sleep 1
      else
        last=$(( ${#STACK[@]} - 1 ))
        CURRENT="${STACK[$last]}"
        unset "STACK[$last]"
        log "Back to '$CURRENT'"
      fi
      ;;
    F)
      hr
      echo "📄 Biggest files under: $(human_pwd) (top $FILES_N)"
      echo "Scanning... (this may take a while)"
      hr
      log "Big files requested at '$CURRENT'"
      list_big_files "$CURRENT" | tee -a "$LOGFILE" || true
      echo
      read -r -p "Press Enter to continue..." _ || true
      ;;
    *)
      # Number selection?
      if [[ "$choice" =~ ^[0-9]+$ ]]; then
        idx=$((choice - 1))

        if (( ${#LINES[@]} == 0 || idx < 0 || idx >= ${#LINES[@]} )); then
          echo "Invalid selection."
          sleep 1
          continue
        fi

        selected_path="$(printf '%s' "${LINES[$idx]}" | awk -F'\t' '{print $2}')"
        if [[ ! -d "$selected_path" ]]; then
          echo "Selection is not a folder (or no access)."
          sleep 1
          continue
        fi

        STACK+=("$CURRENT")
        CURRENT="$selected_path"
        log "Drill into '$CURRENT'"
      else
        echo "Invalid input. Enter a number, or B/R/F/Q."
        sleep 1
      fi
      ;;
  esac
done
