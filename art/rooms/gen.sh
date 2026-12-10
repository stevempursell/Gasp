#!/bin/sh
# Paints one sheet with Gemini. Usage: sh gen.sh ROOM clean|damaged [tag]   or   sh gen.sh frame frame [tag]
# Image 1: the layout (template.png, template_frame.png, or for damaged the chosen clean sheet ROOM/clean.png).
# Images 2 and 3, always the same: the style sheet and the finished big ship.
cd "$(dirname "$0")"
ROOM=$1; KIND=$2; TAG=${3:-v1}
mkdir -p "$ROOM"
P="$(uv run --no-project python prompts.py "$ROOM" "$KIND")"
case "$KIND" in clean) SRC=template.png;; damaged) SRC="$ROOM/clean.png";; frame) SRC=template_frame.png;; esac
uv run --project C:/Users/Steve/.claude/skills/gemini-image-gen/scripts python ../../tools/paint.py "$ROOM/$KIND-$TAG.png" 1:1 2K "$P" \
  "$SRC" ../../docs/direction/reference-8-style-sheet.jpg ../../prototypes/playable-ship/pictures/ship.png 2>&1 | grep -v dev-dependencies
