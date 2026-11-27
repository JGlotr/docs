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
printf '# %s\n\n' "$PRETTY_TITLE" > "$DOC_FILE"
chmod 777 "$DOC_FILE"
echo "Editing: $DOC_FILE"
nano +3 "$DOC_FILE"
echo "Generating page and updating directory..."
"$GENERATOR" "$SLUG"

# Chances are, if you're like me, you've probably referenced a page before it's been weitten.  This is where it'll find if you've referenced a page, and regenerate any page to which you have referenced the new page on, so as to make links work.  
DOC_TITLE=""
if [[ -f "$DOC_FILE" ]]; then
    first_line=$(head -n 1 "$DOC_FILE" 2>/dev/null || true)
    if [[ "$first_line" =~ ^#[[:space:]]+(.*)$ ]]; then
        DOC_TITLE="${BASH_REMATCH[1]}"
    else
        DOC_TITLE="$SLUG"
    fi
fi

echo "Checking for referencing pages to update..."
for file in "$SRC_DIR"/*.md; do
    [[ -e "$file" ]] || continue
    other_slug=$(basename "$file" .md)
    [[ "$other_slug" == "$SLUG" ]] && continue
    if grep -qiE "\[\[[[:space:]]*($SLUG|$DOC_TITLE)(\|[[:space:]]*[^]]+)?\]\]" "$file"; then
        echo "Updating referencing page: $other_slug"
        "$GENERATOR" "$other_slug" >/dev/null 2>&1
    fi
done
echo "Done!  : )  Should be up at /docs/${SLUG}.html"
