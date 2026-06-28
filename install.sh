#!/usr/bin/env bash
# install.sh — Mira skill installer for macOS / Linux
# Copies skill files to ~/.claude/skills/mira/ and command files to ~/.claude/commands/mira/

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SKILL_DIR="$HOME/.claude/skills/mira"
CMD_DIR="$HOME/.claude/commands/mira"

echo ""
echo "Installing Mira skill..."
echo "  Skill dir  : $SKILL_DIR"
echo "  Command dir: $CMD_DIR"
echo ""

# --- Clean install: remove existing skill dir ---
if [ -d "$SKILL_DIR" ]; then
    echo "Removing existing skill dir..."
    rm -rf "$SKILL_DIR"
fi

# --- Create destination directories ---
mkdir -p "$SKILL_DIR"
mkdir -p "$CMD_DIR"

# --- Copy skill files (everything in the repo) ---
echo "Copying skill files..."
cp -r "$SCRIPT_DIR/." "$SKILL_DIR/"

# Remove the install scripts from the skill dir — they don't belong there
rm -f "$SKILL_DIR/install.ps1"
rm -f "$SKILL_DIR/install.sh"

# --- Copy command files to the global commands directory ---
CMD_SRC="$SCRIPT_DIR/.claude/commands/mira"
if [ -d "$CMD_SRC" ]; then
    echo "Copying command files..."
    cp -r "$CMD_SRC/." "$CMD_DIR/"
else
    echo "WARNING: Command source not found: $CMD_SRC" >&2
fi

echo ""
echo "Done. Mira installed successfully."
echo "  Skill files : $SKILL_DIR"
echo "  Commands    : $CMD_DIR"
echo ""
echo "Restart Claude Code (or open a new session) to pick up the /mira:* commands."
