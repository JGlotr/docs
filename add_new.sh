#!/bin/bash
set -euo pipefail

BASE_DIR="/var/www/docs"
SRC_DIR="$BASE_DIR/src"
GENERATOR="$BASE_DIR/posts.sh"

mkdir -p "$SRC_DIR"
# Prompt the user for a name, say if it's invalid or not.  
if [[ $# -ge 1 ]]; then
    RAW_NAME="$1"
else
    read -r -p "Enter document filename slug (e.g., Galadriel): " RAW_NAME
fi
SLUG=$(printf '%s' "$RAW_NAME" | tr '[:upper:]' '[:lower:]' | sed -E 's/[^a-z0-9_-]+/_/g; s/^_+|_+$//g')
if [[ -z "$SLUG" ]]; then
    echo "ERROR: Invalid document name." >&2
    exit 1
fi

# Make the document.  
DOC_FILE="$SRC_DIR/${SLUG}.md"
if [[ -e "$DOC_FILE" ]]; then
    echo "ERROR: Document '$SLUG' already exists at $DOC_FILE." >&2
    echo "Use editdoc to modify it, or change your slug" >&2
    exit 1
fi

# Populate the doc file with title, and prompt the user to edit it.   
PRETTY_TITLE=$(printf '%s' "$SLUG" | tr '_-' ' ' | sed -E 's/\b(.)/\u\1/g')
printf '# %s\n\nWrite your documentation here.\n' "$PRETTY_TITLE" > "$DOC_FILE"
chmod 777 "$DOC_FILE"
echo "Editing: $DOC_FILE"
nano "$DOC_FILE"
echo "Generating page and updating directory..."
"$GENERATOR" "$SLUG"
echo "Done!  : )  Should be up at /docs/${SLUG}.html"
