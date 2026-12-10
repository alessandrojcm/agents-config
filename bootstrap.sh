#!/bin/sh
# Set up (or resync) this config on a machine. Safe to rerun.
set -eu

repo="$HOME/.agents"
script_dir=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd -P)
if [ "$script_dir" != "$(cd "$repo" 2>/dev/null && pwd -P)" ]; then
  echo "Clone this repo to $repo first (dotagents uses ~/.agents as its global home)." >&2
  exit 1
fi

# 1. Tools via mise, available globally through conf.d.
if ! command -v mise >/dev/null 2>&1; then
  echo "Installing mise..."
  curl -fsSL https://mise.run | sh
  PATH="$HOME/.local/bin:$PATH"
fi
mkdir -p "$HOME/.config/mise/conf.d"
ln -sfn "$repo/mise.toml" "$HOME/.config/mise/conf.d/agents.toml"
mise trust --quiet "$repo/mise.toml"
mise install --yes

# 2. ~/.config/opencode -> ~/.agents/opencode
target="$HOME/.config/opencode"
if [ -L "$target" ]; then
  [ "$(readlink "$target")" = "../.agents/opencode" ] || ln -sfn ../.agents/opencode "$target"
elif [ -e "$target" ]; then
  backup="$target.bak-$(date +%Y%m%d%H%M%S)"
  echo "Moving existing $target to $backup"
  mv "$target" "$backup"
  ln -s ../.agents/opencode "$target"
else
  mkdir -p "$HOME/.config"
  ln -s ../.agents/opencode "$target"
fi

# 3. Skills and agents, then plugin dependencies.
(cd "$repo" && mise exec -- dotagents install)
(cd "$repo/opencode" && mise exec -- bun install)

# 4. Resync after `git pull`. GitButler's `but pull` does not run this hook;
#    run `mise run agents-sync` after it instead.
hook="$repo/.git/hooks/post-merge"
if [ -d "$repo/.git/hooks" ]; then
  cat > "$hook" <<'EOF'
#!/bin/sh
"$HOME/.agents/bootstrap.sh" || echo "agents-config: resync failed; run ~/.agents/bootstrap.sh"
EOF
  chmod +x "$hook"
fi

# 5. Things mise cannot install.
missing=""
command -v opencode >/dev/null 2>&1 || missing="$missing\n  - opencode: https://opencode.ai"
command -v but >/dev/null 2>&1 || missing="$missing\n  - GitButler CLI (but): install GitButler, then enable its CLI"
[ -x "$HOME/.local/bin/browse" ] || missing="$missing\n  - browse at ~/.local/bin/browse, plus its Chrome extension"
if [ -n "$missing" ]; then
  printf "Still to install by hand:%b\n" "$missing"
fi

echo "Done. Machine-only settings (extra MCP servers, keys) go in ~/.config/opencode/opencode.json, which is gitignored."
echo "Sign in to your model provider, then start OpenCode or run /reload."
