#!/bin/bash
set -euo pipefail

BASE_DIR="/var/www/docs"
SRC_DIR="$BASE_DIR/src"
DOCS_DIR="$BASE_DIR/docs"
LOOKUP_FILE="$BASE_DIR/lookup.txt"
INDEX_FILE="$BASE_DIR/directory.html"

mkdir -p "$SRC_DIR" "$DOCS_DIR"

html_escape() {
    local text="$1"
    text="${text//&nbsp;/HTMLENTITY_NBSP}"
    text=$(printf '%s' "$text" | sed \
        -e 's/\&/\&amp;/g' \
        -e 's/</\&lt;/g' \
        -e 's/>/\&gt;/g' \
        -e 's/"/\&quot;/g')
    text="${text//HTMLENTITY_NBSP/\&nbsp;}"
    printf '%s' "$text"
}

# Gets the Document title from the first line of the program.
get_doc_title() {
    local file="$1"
    local first_line
    first_line=$(head -n 1 "$file" 2>/dev/null || true)
    if [[ "$first_line" =~ ^#[[:space:]]+(.*)$ ]]; then
        printf '%s' "${BASH_REMATCH[1]}"
    else
        basename "$file" .md
    fi
}

# Makes the lookup table for all the documents.
build_lookup_table() {
    : > "$LOOKUP_FILE"
    local file slug title
    for file in "$SRC_DIR"/*.md; do
        [[ -e "$file" ]] || continue
        slug=$(basename "$file" .md)
        title=$(get_doc_title "$file")
        printf '%s -- /docs/%s.html -- %s\n' "$title" "$slug" "$slug" >> "$LOOKUP_FILE"
    done
    printf 'Directory -- /directory.html -- directory\n' >> "$LOOKUP_FILE"
}

# Step one of Markdown (Or, I guess, in order of execution, not, but I digress).  This handles all of the inline markdown stuff, like strikthrough, bold, italics, etc.
format_inline() {
    local line="$1"
    local -a code_snippets=()
    local count=0
    while [[ "$line" =~ \`([^\`]+)\` ]]; do
        local full_match="${BASH_REMATCH[0]}"
        local code_content="${BASH_REMATCH[1]}"
        code_snippets[$count]="$code_content"
        line="${line/"$full_match"/__CODE_PLACEHOLDER_${count}__}"
        ((count++))
    done
    # External Links
    line=$(printf '%s' "$line" | sed -E 's/\[([^]]+)\]\(([^)]+)\)/<a href="\2">\1<\/a>/g')
    # Internal Links
    while [[ "$line" =~ \[\[([^\]]+)\]\] ]]; do
        local full_match="${BASH_REMATCH[0]}"
        local inner="${BASH_REMATCH[1]}"
        local target="$inner"
        local label="$inner"
        if [[ "$inner" == *"|"* ]]; then
            target="${inner%%|*}"
            label="${inner#*|}"
        fi
        local url=""
        if [[ -s "$LOOKUP_FILE" ]]; then
            url=$(awk -v t="$target" '
                BEGIN { IGNORECASE = 1 }
                {
                    sub(/\r$/, "", $0)
                    idx1 = index($0, " -- ")
                    if (idx1 == 0) next
                    title = substr($0, 1, idx1 - 1)
                    rest = substr($0, idx1 + 4)
                    idx2 = index(rest, " -- ")
                    if (idx2 == 0) next
                    u = substr(rest, 1, idx2 - 1)
                    slug = substr(rest, idx2 + 4)
                    gsub(/^[[:space:]]+|[[:space:]]+$/, "", title)
                    gsub(/^[[:space:]]+|[[:space:]]+$/, "", slug)
                    if (tolower(title) == tolower(t) || tolower(slug) == tolower(t)) {
                        print u
                        exit
                    }
                }
            ' "$LOOKUP_FILE")
        fi
        local replacement
        if [[ -n "$url" ]]; then
            replacement="<a href=\"$url\">$label</a>"
        else
            replacement="<span class=\"broken-link\" title=\"Page not found: $target\">$label</span>"
        fi
        line="${line/"$full_match"/"$replacement"}"
    done

    # Code ``
    line=$(printf '%s' "$line" | sed -E 's/`([^`]*)`/<code>\1<\/code>/g')
    # Bold ** **
    line=$(printf '%s' "$line" | sed -E 's/\*\*([^*]+)\*\*/<strong>\1<\/strong>/g')
    # Strikethrough ~~ ~~
    line=$(printf '%s' "$line" | sed -E 's/~~([^~]+)~~/<del>\1<\/del>/g')
    # Italics * *
    line=$(printf '%s' "$line" | sed -E 's/\*([^*]+)\*/<em>\1<\/em>/g')
    local i=0
    while (( i < count )); do
        local esc_code
        esc_code=$(html_escape "${code_snippets[$i]}")
        line="${line//__CODE_PLACEHOLDER_${i}__/<code>$esc_code<\/code>}"
        ((i++))
    done
    printf '%s' "$line"
}

# Markdown to HTML part 2, non-inline stuffs.
markdown_to_html() {
    local line
    local in_paragraph=0
    local in_list=0
    local in_table=0
    local table_header_done=0
    local in_code_block=0
    close_blocks() {
        if (( in_paragraph )); then printf '</p>\n'; in_paragraph=0; fi
        if (( in_list )); then printf '</ul>\n'; in_list=0; fi
        if (( in_table )); then printf '</tbody></table>\n'; in_table=0; table_header_done=0; fi
    }
    FENCE='```'
    while IFS= read -r line || [[ -n "$line" ]]; do
        # Handle Code Blocks
        line="${line%$'\r'}"
        #if [[ "$line" =~ ^[[:space:]]*\`{3,}[[:space:]]* ]]; then
        if [[ "$line" =~ ^[[:space:]]*$FENCE ]]; then
            if (( in_code_block )); then
                printf '</code></pre>\n'
                in_code_block=0
            else
                close_blocks
                printf '<pre><code>'
                in_code_block=1
            fi
            continue
        fi
        if (( in_code_block )); then
            html_escape "$line"
            printf '\n'
            continue
        fi
       if [[ -z "${line// }" ]]; then
            close_blocks
            continue
        fi

        # Tables
        if [[ "$line" == *\|* ]] && [[ ! "$line" =~ ^[[:space:]]*([-*][[:space:]])+ ]]; then
            if (( in_paragraph )); then printf '</p>\n'; in_paragraph=0; fi
            if (( in_list )); then printf '</ul>\n'; in_list=0; fi
            if [[ "$line" =~ ^[[:space:]]*\|?[[:space:]]*[:?-]+[[:space:]]*(\|[[:space:]]*[:?-]+[[:space:]]*)+\|?[[:space:]]*$ ]]; then
                continue
            fi
            if (( ! in_table )); then
                printf '<table><thead>\n'
                in_table=1
                table_header_done=0
            fi
            local tag="td"
            (( ! table_header_done )) && tag="th"
            printf '<tr>'
            local trimmed="$line"
            trimmed="${trimmed#"${trimmed%%[![:space:]]*}"}"
            trimmed="${trimmed%"${trimmed##*[![:space:]]}"}"
            [[ "$trimmed" == \|* ]] && trimmed="${trimmed#|}"
            [[ "$trimmed" == *\| ]] && trimmed="${trimmed%|}"
            IFS='|' read -ra cells <<< "$trimmed"
            for cell in "${cells[@]}"; do
                cell="${cell#"${cell%%[![:space:]]*}"}"
                cell="${cell%"${cell##*[![:space:]]}"}"
                cell=$(html_escape "$cell")
                cell=$(format_inline "$cell")
                printf '<%s>%s</%s>' "$tag" "$cell" "$tag"
            done
            printf '</tr>\n'
            if (( ! table_header_done )); then
                printf '</thead><tbody>\n'
                table_header_done=1
            fi
            continue
        else
            if (( in_table )); then
                printf '</tbody></table>\n'
                in_table=0
                table_header_done=0
            fi
        fi

    # Unordered lists
        if [[ "$line" =~ ^([[:space:]]*)([-*])[[:space:]]+(.*)$ ]]; then
            if (( in_paragraph )); then printf '</p>\n'; in_paragraph=0; fi
            local list_buf=""
            while [[ "$line" =~ ^([[:space:]]*)([-*])[[:space:]]+(.*)$ ]]; do
                local item="${BASH_REMATCH[3]}"
                local indent="${BASH_REMATCH[1]}"
                item=$(html_escape "$item")
                item=$(format_inline "$item")
                list_buf+="${indent}|${item}"$'\n'
                IFS= read -r line || { line=""; break; }
                line="${line%$'\r'}"
            done
            printf '%s' "$list_buf" | awk -F'|' '
                NF == 2 {
                    lvl = int(length($1) / 2)
                    if (NR == 1) { print "<ul>"; cur = lvl }
                    while (lvl > cur) { print "<ul>"; cur++ }
                    while (lvl < cur) { print "</ul>"; cur-- }
                    print "<li>" $2 "</li>"
                }
                END {
                    while (cur >= 0) { print "</ul>"; cur-- }
                }
            '
            [[ -z "$line" ]] && continue
        fi
        
        line="${line//<br>/__HTML_BR__}"
        local esc_line
        esc_line=$(html_escape "$line")

        # Headings 1 - 6.
        if [[ "$esc_line" =~ ^(######|#####|####|###|##|#)[[:space:]]+(.*)$ ]]; then
            close_blocks
            local level=${#BASH_REMATCH[1]}
            local content
            content=$(format_inline "${BASH_REMATCH[2]}")
            printf '<h%d>%s</h%d>\n' "$level" "$content" "$level"
            continue
        fi
    line=$(format_inline "$esc_line")
    line="${line//__HTML_BR__/<br>}"
        if (( ! in_paragraph )); then
            printf '<p>'
            in_paragraph=1
        fi
        printf '%s' "$line"
    done
    close_blocks
}


# Generates the document you're actively working on.
generate_single_doc() {
    local slug="${1:-}"
    local base_dir="${BASE_DIR:-.}"
    [[ -z "$slug" ]] && echo "Error: No slug provided to generate_single_doc" && return 1
    local src_file="$SRC_DIR/${slug}.md"
    local out_file="$DOCS_DIR/${slug}.html"
    if [[ ! -f "$src_file" ]]; then
        echo "ERROR: Source file not found: $src_file" >&2
        return 1
    fi
    local title
    title=$(html_escape "$(get_doc_title "$src_file")")
    local owner
    owner=$(html_escape "$(stat -c '%U' "$src_file")")
    local mod_date
    mod_date=$(date -r "$src_file" "+%B %-d, %Y at %H:%M")
    cat > "$out_file" <<HTML
<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>$title - Docs</title>
    <link rel="stylesheet" href="/style.css?v=2">
</head>
<body>
<div id="root">
    <div class="nav-bar">
        <a href="/directory.html">&larr; Back to Documentation Directory</a><br>
        <a href="/docs/index.html">&larr; Back to The Home Page</a>
    </div>
    <article class="post">
        <div class="post-meta">
            <span>Last Updated: $mod_date</span>
            <span>/docs/${slug}.html</span>
            <span><a href="/src/${slug}.md">View Source (.md)</a></span>
        </div>
        <div class="post-content">
HTML
    if [[ -s "$src_file" ]]; then
        markdown_to_html < "$src_file" >> "$out_file"
    else
        echo '<p><em>(This documentation page is empty.)</em></p>' >> "$out_file"
    fi
cat >> "$out_file" <<HTML
        </div>
        <div class="post-author">
            Maintained by: $owner
        </div>
    </article>
HTML

    #
    local hist_dir="$base_dir/history/$slug"
    if [[ -d "$hist_dir" ]]; then
        shopt -s nullglob
        local hist_files=("$hist_dir"/*.md)
        shopt -u nullglob
        if (( ${#hist_files[@]} > 0 )); then
            cat >> "$out_file" <<HTML
        <div class="post-content">
            <h3>Version History</h3>
            <ul>
HTML
            for hist_file in "${hist_files[@]}"; do
                local filename=""
                filename=$(basename "$hist_file")
                # Pretty Names
                local base_name="${filename%.md}"
                local ts_part="${base_name#${slug}_}"
                local formatted_date="$ts_part"
                if [[ ${#ts_part} -eq 15 ]] && [[ "$ts_part" =~ ^[0-9]{8}_[0-9]{6}$ ]]; then
                    local y="${ts_part:0:4}"
                    local m="${ts_part:4:2}"
                    local d="${ts_part:6:2}"
                    local h="${ts_part:9:2}"
                    local min="${ts_part:11:2}"
                    local s="${ts_part:13:2}"
                    formatted_date=$(date -d "$y-$m-$d $h:$min:$s" "+%B %d, %Y at %H:%M" 2>/dev/null || echo "$ts_part")
                fi
                # Get author
                local hist_author="root"
                if [[ -e "$hist_file" ]]; then
                    hist_author=$(stat -c '%U' "$hist_file" 2>/dev/null || echo "root")
                fi
                printf '            <li><a href="/history/%s/%s">%s</a> &mdash; Edited by <strong>%s</strong></li>\n' "$slug" "$filename" "$formatted_date" "$hist_author" >> "$out_file"
            done
            cat >> "$out_file" <<HTML
            </ul>
        </div>
HTML
        fi
    fi
    cat >> "$out_file" <<HTML
    <div id="footer">
        it's a Documentation System &mdash; Merry fun-fun times! <br><a href="https://jglotr.org">https://jglotr.org</a>
    </div>
</div>
</body>
</html>
HTML
    #chmod 644 "$out_file"
    echo "Generated doc: $out_file"
}

# Generate the directory Index.
generate_directory_index() {
    cat > "$INDEX_FILE" <<HTML
<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>Documentation Directory</title>
    <link rel="stylesheet" href="/style.css">
</head>
<body>
<div id="root">
    <div class="nav-bar">
        <a href="/directory.html">&larr; Back to Documentation Directory</a><br>
        <a href="/docs/index.html">&larr; Back to The Home Page</a>
    </div>
    <main class="post">
        <div class="post-meta">
            <span>Last Updated: $(date +"%B %-d, %Y at %H:%M")</span>
            <span>/directory.html</span>
        </div>
        <h2>All Documentation Pages</h2>
        <p>Every Guide, Shenanigan, and Reference errata, all in one place!</p>
        <div class="doc-directory-list">
HTML
    if [[ -s "$LOOKUP_FILE" ]]; then
        sort -f -k1,1 "$LOOKUP_FILE" | while IFS= read -r line; do
            [[ -z "$line" ]] && continue
            line="${line//[$'\r']}"
            title="${line%% -- *}"
            rest="${line#* -- }"
            url="${rest%% -- *}"
            slug="${rest#* -- }"
            local src_file="$SRC_DIR/${slug}.md"
            local mod_date="Unknown"
            local author="Unknown"
            if [[ -f "$src_file" ]]; then
                mod_date=$(date -r "$src_file" "+%Y-%m-%d")
                author=$(stat -c '%U' "$src_file")
            fi
            local esc_title
            esc_title=$(html_escape "$title")
            cat >> "$INDEX_FILE" <<ROW
            <a href="$url">$esc_title</a> -- <code>$url</code> -- $mod_date -- Last Updated By: $author<br>
ROW
        done
    else
        echo '<p><em>No documentation pages found yet.</em></p>' >> "$INDEX_FILE"
    fi
    cat >> "$INDEX_FILE" <<'HTML'
        </div>
    </main>
    <div id="footer">
        it's a Documentation System &mdash; Merry fun-fun times! <br><a href="https://jglotr.org">https://jglotr.org</a>
    </div>
</div>
</body>
</html>
HTML
    #chmod 644 "$INDEX_FILE"
    echo "Updated directory: $INDEX_FILE"
}

# And now, the actual main function...
build_lookup_table
if [[ $# -eq 0 ]]; then
    echo "Usage: $0 <slug> | --index-only" >&2
    exit 1
elif [[ "$1" == "--index-only" ]]; then
    generate_directory_index
else
    generate_single_doc "$1"
    generate_directory_index
fi
