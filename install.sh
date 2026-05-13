#!/usr/bin/env bash
# ClaudeKit Engineer installer for Linux/macOS
#
# Usage:
#   ./install.sh                installs to ~/.claude/ (global, default)
#   ./install.sh --local        installs to ./.claude/ in current directory
#   ./install.sh --both         installs to both global and local
#   ./install.sh -h | --help    show usage
#
# Safe to re-run: preserves your existing settings.json keys (credentials,
# history, cache untouched) and only overwrites the kit's components.

set -e

REPO_DIR="$(cd "$(dirname "$0")" && pwd)"
SOURCE_DIR="$REPO_DIR/claude"

MODE="global"
case "${1:-}" in
    ""|--global) MODE="global" ;;
    --local)     MODE="local" ;;
    --both)      MODE="both" ;;
    -h|--help)
        sed -n '2,11p' "$0" | sed 's/^# \{0,1\}//'
        exit 0
        ;;
    *)
        echo "Unknown option: $1" >&2
        echo "Try: $0 --help" >&2
        exit 1
        ;;
esac

if [ ! -d "$SOURCE_DIR" ]; then
    echo "Error: source folder not found at $SOURCE_DIR" >&2
    exit 1
fi

install_to() {
    local target="$1"
    local label="$2"

    echo ""
    echo "╭─────────────────────────────────────────╮"
    echo "│  ClaudeKit Engineer → $label"
    echo "╰─────────────────────────────────────────╯"
    echo "  Target: $target"
    echo ""

    mkdir -p "$target"

    echo "📁 Installing components..."
    local folders="agents commands hooks skills scripts workflows output-styles rules schemas"
    for folder in $folders; do
        if [ -d "$SOURCE_DIR/$folder" ]; then
            echo "  • $folder/"
            rm -rf "$target/$folder"
            cp -R "$SOURCE_DIR/$folder" "$target/"
        fi
    done

    echo "📄 Copying config files..."
    local files="statusline.cjs statusline.sh statusline.ps1 metadata.json .env.example .ck.json .ckignore .mcp.json.example"
    for file in $files; do
        if [ -f "$SOURCE_DIR/$file" ]; then
            cp "$SOURCE_DIR/$file" "$target/"
        fi
    done

    if [ -f "$SOURCE_DIR/settings.json" ]; then
        echo "🔧 Merging settings.json..."
        if command -v node >/dev/null 2>&1; then
            CK_USER_SETTINGS="$target/settings.json" \
            CK_REPO_SETTINGS="$SOURCE_DIR/settings.json" \
            node -e '
                const fs = require("fs");
                const userPath = process.env.CK_USER_SETTINGS;
                const repoPath = process.env.CK_REPO_SETTINGS;
                let user = {};
                let repo = {};
                if (fs.existsSync(userPath)) {
                    try { user = JSON.parse(fs.readFileSync(userPath, "utf8")); }
                    catch (e) { console.log("  ! Could not parse existing settings.json, defaults will be used"); }
                }
                repo = JSON.parse(fs.readFileSync(repoPath, "utf8"));
                const merged = { ...repo, ...user };
                if (repo.hooks !== undefined) merged.hooks = repo.hooks;
                if (repo.statusLine !== undefined) merged.statusLine = repo.statusLine;
                if (repo.includeCoAuthoredBy !== undefined) merged.includeCoAuthoredBy = repo.includeCoAuthoredBy;
                fs.writeFileSync(userPath, JSON.stringify(merged, null, 2));
                console.log("  ✓ settings.json merged");
            '
        else
            echo "  ! Node.js not found — copying settings.json without merge"
            cp "$SOURCE_DIR/settings.json" "$target/settings.json"
        fi

        local home_path="$HOME"
        if [[ "$OSTYPE" == "darwin"* ]]; then
            sed -i '' "s|{{HOME}}|$home_path|g" "$target/settings.json"
        else
            sed -i "s|{{HOME}}|$home_path|g" "$target/settings.json"
        fi
    fi

    chmod +x "$target"/statusline.sh 2>/dev/null || true
    chmod +x "$target"/statusline.cjs 2>/dev/null || true
    chmod +x "$target"/hooks/*.cjs 2>/dev/null || true
    chmod +x "$target"/hooks/*.sh 2>/dev/null || true
    chmod +x "$target"/scripts/*.sh 2>/dev/null || true

    local skill_count agent_count hook_count cmd_count
    skill_count=$(find "$target/skills" -mindepth 1 -maxdepth 1 -type d 2>/dev/null | wc -l | tr -d ' ')
    agent_count=$(find "$target/agents" -maxdepth 1 -name "*.md" 2>/dev/null | wc -l | tr -d ' ')
    hook_count=$(find "$target/hooks" -maxdepth 1 \( -name "*.cjs" -o -name "*.sh" \) 2>/dev/null | wc -l | tr -d ' ')
    cmd_count=$(find "$target/commands" -name "*.md" 2>/dev/null | wc -l | tr -d ' ')

    echo ""
    echo "  ✓ Installed to $target"
    echo "    Skills:   $skill_count"
    echo "    Agents:   $agent_count"
    echo "    Hooks:    $hook_count"
    echo "    Commands: $cmd_count"
}

case "$MODE" in
    global) install_to "$HOME/.claude" "Global (~/.claude)" ;;
    local)  install_to "$PWD/.claude"  "Local ($PWD/.claude)" ;;
    both)
        install_to "$HOME/.claude" "Global (~/.claude)"
        install_to "$PWD/.claude"  "Local ($PWD/.claude)"
        ;;
esac

echo ""
echo "╭─────────────────────────────────────────╮"
echo "│  ✓ Installation complete                │"
echo "╰─────────────────────────────────────────╯"
echo ""
echo "Next steps:"
echo "  1. Restart Claude Code"
echo "  2. Run: claude"
echo "  3. Try: /agents or /help"
echo ""
echo "Your existing credentials, history, and cache were preserved."
