#!/bin/bash
set -euo pipefail

# Options
SITE_NAME="test.example.com"
BASE_DIR="/var/www/docs"
SRC_DIR="$BASE_DIR/src"
DOCS_DIR="$BASE_DIR/docs"
HISTORY_DIR="$BASE_DIR/history"
GENERATOR="$BASE_DIR/posts.sh"
REGEN_SCRIPT="$BASE_DIR/regen_post.sh"
ADD_DOC="$BASE_DIR/add_new.sh"
EDIT_DOC="$BASE_DIR/edit_post.sh"
DOCS_NAME="docs.conf"
VHOST="/etc/apache2/sites-available/$DOCS_NAME"

if [[ $EUID -ne 0 ]]; then
    echo "ERROR: Run this installer as root." >&2
    exit 1
fi

echo "This will install the Documentation system in $BASE_DIR."
read -p "Are you sure? (y/n): " -n 1 -r
echo
if [[ ! $REPLY =~ ^[Yy]$ ]]; then
    echo ": ("
    exit 1
fi

# Make the directories we need.  
mkdir -p "$SRC_DIR" "$DOCS_DIR" "$HISTORY_DIR"
# Download Apache.  
if command -v apt-get >/dev/null 2>&1; then
    export DEBIAN_FRONTEND=noninteractive
    apt-get update
    apt-get install -y apache2
fi
# Make our vhost file.  
cat > "$VHOST" <<EOF
<VirtualHost *:80>
    ServerName $SITE_NAME
    DocumentRoot "$BASE_DIR"

    <Directory "$BASE_DIR">
        Options -Indexes
        AllowOverride None
        Require all granted
    </Directory>

    ErrorLog \${APACHE_LOG_DIR}/docs-error.log
    CustomLog \${APACHE_LOG_DIR}/docs-access.log combined
</VirtualHost>
EOF

a2ensite $DOCS_NAME

# Make ln, so adddoc, editdoc, and regendoc are all commands the user can run.  
ln -sf "$ADD_DOC" /usr/local/bin/adddoc
ln -sf "$EDIT_DOC" /usr/local/bin/editdoc
ln -sf "$REGEN_SCRIPT" /usr/local/bin/regendoc

# Permissions (777 on folders and 777 on files.  Seems about right for what we want to do?  
find "$BASE_DIR" -type d -exec chmod 777 {} +
find "$BASE_DIR" -type f -exec chmod 777 {} +
chmod 755 "$GENERATOR" "$REGEN_SCRIPT" "$ADD_DOC" "$EDIT_DOC"

systemctl enable apache2
systemctl reload apache2

# Create a start page.  
WELCOME_FILE="$SRC_DIR/welcome.md"
if [[ ! -f "$WELCOME_FILE" ]]; then
    cat > "$WELCOME_FILE" <<'DOC'
# Welcome to Docs

Welcome to Docs, a new flat-featured documentation system!   I was growing a little frustraed with the options out there, and their limitations, so started work on my own, that... certainly does something.  

It's relatively simple, functions on nearly everything, and is quite portable.  Cool, eh?   The functionaility is provided by a number of bash scripts, more info below!

Every page uses the text after `#` on **Line 1** As the cannonical page title, so is very imporant.  

## Oooo Features!  

* **Internal Links:** Link to other docs using `[[Welcome to Docs]]` [[Welcome to Docs]] or custom aliases like `[[Welcome to Docs|Home Page]]`, [[Welcome to Docs|Home Page]].
* **External Links:** Standard Markdown links work too, such as [My Homepage](https://jglotr.org).
* **Formatting and Markdown Support:** Ooo Markdown Support!  **bold**, *italic*, ~~strikethrough~~, `inline code`, h1-h6, unordered lists, and tables are all supported!  

| Command | Action |
| :--- | :--- |
| `adddoc` | Create a new doc page |
| `editdoc` | Edit an existing doc page, and backup the previous iteration |
| `regendocs` | regenerate everything, and fix static links |

A fun little project indeed.  : )

-JGlotr
DOC
    chmod 777 "$WELCOME_FILE"
fi

INDEX_SRC="$SRC_DIR/index.md"
if [[ ! -f "$INDEX_SRC" ]]; then
    cat << 'EOF' > "$INDEX_SRC"
# Home

Welcome to the docs homepage!

- [[Welcome to Docs]]
- [[Directory]]

EOF
    chmod 777 "$INDEX_SRC"
fi

"$REGEN_SCRIPT"

if [[ -f "$DOCS_DIR/index.html" ]]; then
    ln -sf docs/index.html "$BASE_DIR/index.html"
fi

echo
echo "Installation complete!"
echo "Directory:  http://$SITE_NAME/directory.html"
echo "Commands:   adddoc, editdoc, regendoc"
