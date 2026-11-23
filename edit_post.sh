#!/bin/bash
set -euo pipefail

BASE_DIR="/var/www/docs"
SRC_DIR="$BASE_DIR/src"
HISTORY_DIR="$BASE_DIR/history"
GENERATOR="$BASE_DIR/posts.sh"
FULL_REGEN="$BASE_DIR/regen_post.sh"
src_file=""

# Mkdir, and also ERRORS.  
mkdir -p "$SRC_DIR" "$HISTORY_DIR"
mapfile -t DOCS < <(find "$SRC_DIR" -maxdepth 1 -type f -name '*.md' -printf '%f\n' | sort)
if (( ${#DOCS[@]} == 0 )); then
    echo "No documentation files found in $SRC_DIR."
    exit 0
fi

# Make a list of all docs.  
LABELS=()
for filename in "${DOCS[@]}"; do
    slug="${filename%.md}"
    first_line=$(head -n 1 "$SRC_DIR/$filename" 2>/dev/null || true)
    if [[ "$first_line" =~ ^#[[:space:]]+(.*)$ ]]; then
        title="${BASH_REMATCH[1]}"
    else
        title="(No # Title)"
    fi
    author=$(stat -c '%U' "$SRC_DIR/$filename")
    LABELS+=("$title  [/docs/${slug}.html] -- $author")
done

selected=0
first=0

# display for the user, 
while true; do
    rows=$(tput lines)
    visible=$((rows - 5))
    (( visible < 1 )) && visible=1
    if (( selected < first )); then
        first=$selected
    elif (( selected >= first + visible )); then
        first=$((selected - visible + 1))
    fi
    clear
    echo "Select a document to edit (Arrows & Enter, q to quit):"
    echo
    last=$((first + visible))
    (( last > ${#DOCS[@]} )) && last=${#DOCS[@]}

    for ((i = first; i < last; i++)); do
        if (( i == selected )); then
            printf "> %s\n" "${LABELS[$i]}"
        else
            printf "  %s\n" "${LABELS[$i]}"
        fi
    done
    echo
    printf "Showing %d-%d of %d docs\n" "$((first + 1))" "$last" "${#DOCS[@]}"
    key=""
    IFS= read -rsn1 key || break
    if [[ "$key" == $'\x1b' ]]; then
        rest=""
        IFS= read -rsn2 -t 1 rest || true
        key="ESC$rest"
    fi
    case "$key" in
        ESC[A)
            (( selected > 0 )) && selected=$((selected - 1))
            ;;
        # Handle editing the document, and storing a copy of the old md file.  
        ESC[B)
            (( selected < ${#DOCS[@]} - 1 )) && selected=$((selected + 1))
            ;;
        "")
            filename="${DOCS[$selected]}"
            slug="${filename%.md}"
            doc_path="$SRC_DIR/$filename"
            old_title=$(head -n 1 "$doc_path" 2>/dev/null || true)
            #backup_file="$HISTORY_DIR/${slug}_$(date '+%Y%m%d_%H%M%S').md.bak"
            DOC_HISTORY_DIR="$BASE_DIR/history/$slug"
            mkdir -p "$DOC_HISTORY_DIR"
            timestamp=$(date "+%Y%m%d_%H%M%S")
            backup_file="$DOC_HISTORY_DIR/${slug}_$timestamp.md"
            #cp "$src_file" "$DOC_HISTORY_DIR/${slug}_$timestamp.md"
            cp "$doc_path" "$backup_file"
            clear
            echo "Editing: $doc_path (Backup saved to $backup_file)"
            nano "$doc_path"
            clear
            if cmp -s "$doc_path" "$backup_file"; then
                rm -f "$backup_file"
                echo "No changes made."
                exit 0
            fi
            new_title=$(head -n 1 "$doc_path" 2>/dev/null || true)
            if [[ "$old_title" != "$new_title" ]]; then
                echo "Document title changed; regenerating all cross-links..."
                "$FULL_REGEN"
            else
                echo "Regenerating /docs/${slug}.html..."
                "$GENERATOR" "$slug"
            fi
            echo "Done."
            exit 0
            ;;
        q|Q|ESC)
            clear
            exit 0
            ;;
    esac
done
clear
