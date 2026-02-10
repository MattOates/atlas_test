#!/usr/bin/env bash
# scripts/toggle-atlas-mode.sh
#
# Toggles atlas.hcl between "free" and "pro" mode by swapping blocks
# delimited by @free-begin/@free-end and @pro-begin/@pro-end markers.
#
# Lines inside @pro blocks are commented out in free mode and active in pro.
# Lines inside @free blocks are active in free mode and commented out in pro.
#
# Usage:
#   ./scripts/toggle-atlas-mode.sh free   # tables only (default)
#   ./scripts/toggle-atlas-mode.sh pro    # tables + roles/permissions (requires atlas login)
#   ./scripts/toggle-atlas-mode.sh show   # print the current mode

set -euo pipefail

CONFIG="atlas.hcl"

if [[ ! -f "$CONFIG" ]]; then
  echo "Error: $CONFIG not found. Run this from the project root." >&2
  exit 1
fi

# Detect current mode by checking if any @free-begin block has an active
# (uncommented) line.
detect_mode() {
  local in_free=0
  while IFS= read -r line; do
    if [[ "$line" =~ @free-begin ]]; then in_free=1; continue; fi
    if [[ "$line" =~ @free-end ]]; then in_free=0; continue; fi
    if (( in_free )); then
      local trimmed="${line#"${line%%[![:space:]]*}"}"
      # Skip empty lines
      [[ -z "$trimmed" ]] && continue
      # If the line does NOT start with //, this block is active -> free mode
      if [[ "$trimmed" != //* ]]; then
        echo "free"
        return
      fi
    fi
  done < "$CONFIG"
  echo "pro"
}

# Process the file: for each tagged block, either comment or uncomment its
# content lines. Marker lines are always left as-is (always commented).
#
# $1 = "free" or "pro"
apply_mode() {
  local mode="$1"
  local current_block=""   # "", "free", or "pro"
  local tmp
  tmp=$(mktemp)

  while IFS= read -r line; do
    # Detect markers
    if [[ "$line" =~ @free-begin ]]; then
      echo "$line" >> "$tmp"; current_block="free"; continue
    fi
    if [[ "$line" =~ @free-end ]]; then
      echo "$line" >> "$tmp"; current_block=""; continue
    fi
    if [[ "$line" =~ @pro-begin ]]; then
      echo "$line" >> "$tmp"; current_block="pro"; continue
    fi
    if [[ "$line" =~ @pro-end ]]; then
      echo "$line" >> "$tmp"; current_block=""; continue
    fi

    # Outside any block -- pass through unchanged
    if [[ -z "$current_block" ]]; then
      echo "$line" >> "$tmp"
      continue
    fi

    # Inside a block -- determine if this block should be active or commented
    local should_be_active=0
    if [[ "$current_block" == "$mode" ]]; then
      should_be_active=1
    fi

    # Get leading whitespace and the rest
    local indent="${line%%[![:space:]]*}"
    local trimmed="${line#"${line%%[![:space:]]*}"}"

    # Skip truly empty lines
    if [[ -z "$trimmed" ]]; then
      echo "$line" >> "$tmp"
      continue
    fi

    if (( should_be_active )); then
      # Uncomment: strip one "// " prefix if present
      if [[ "$trimmed" == "// "* ]]; then
        echo "${indent}${trimmed#// }" >> "$tmp"
      elif [[ "$trimmed" == "//"* ]]; then
        echo "${indent}${trimmed#//}" >> "$tmp"
      else
        # Already uncommented
        echo "$line" >> "$tmp"
      fi
    else
      # Comment: add "// " prefix if not already commented
      if [[ "$trimmed" == //* ]]; then
        echo "$line" >> "$tmp"
      else
        echo "${indent}// ${trimmed}" >> "$tmp"
      fi
    fi
  done < "$CONFIG"

  cp "$tmp" "$CONFIG"
  rm "$tmp"
}

case "${1:-show}" in
  free)
    current=$(detect_mode)
    if [[ "$current" == "free" ]]; then
      echo "Already in free mode."
      exit 0
    fi
    apply_mode "free"
    echo "Switched to free mode (tables only)."
    ;;
  pro)
    current=$(detect_mode)
    if [[ "$current" == "pro" ]]; then
      echo "Already in pro mode."
      exit 0
    fi
    apply_mode "pro"
    echo "Switched to pro mode (tables + roles/permissions)."
    echo "Make sure you have run: atlas login"
    ;;
  show)
    echo "Current mode: $(detect_mode)"
    ;;
  *)
    echo "Usage: $0 {free|pro|show}" >&2
    exit 1
    ;;
esac
