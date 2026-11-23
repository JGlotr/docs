#!/bin/bash
set -euo pipefail

BASE_DIR="/var/www/docs"
SRC_DIR="$BASE_DIR/src"
DOCS_DIR="$BASE_DIR/docs"
GENERATOR="$BASE_DIR/posts.sh"

echo "Regenerate all docs.  "

# Remove HTML files that don't have a linked markdown file.  
for html_file in "$DOCS_DIR"/*.html; do
    [[ -e "$html_file" ]] || continue
    slug=$(basename "$html_file" .html)
    if [[ ! -f "$SRC_DIR/${slug}.md" ]]; then
        echo "Removing orphaned page: $html_file"
        rm -f "$html_file"
    fi
done

# Make lookup table.  
"$GENERATOR" --index-only

# Regenerate every Doc file.  
count=0
for md_file in "$SRC_DIR"/*.md; do
    [[ -e "$md_file" ]] || continue
    slug=$(basename "$md_file" .md)
    "$GENERATOR" "$slug"
    count=$((count + 1))
done

echo "Regeneration Complete: ($count pages built)"
