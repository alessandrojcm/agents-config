#!/bin/sh
# Set up (or resync) this config on a machine. Safe to rerun.
#   bootstrap.sh       everything: tools, OpenCode, Pi
#   bootstrap.sh --pi  Pi only: skills and ~/.config/pi/AGENTS.md. For a Pi server,
#                      where mise's node = "latest" would shadow the Node Pi runs on.
set -eu

mode="${1:-}"
case "$mode" in
  ""|--pi) ;;
  *) echo "Usage: bootstrap.sh [--pi]" >&2; exit 2 ;;
esac

repo="$HOME/.agents"
script_dir=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd -P)
if [ "$script_dir" != "$(cd "$repo" 2>/dev/null && pwd -P)" ]; then
  echo "Clone this repo to $repo first (dotagents uses ~/.agents as its global home)." >&2
  exit 1
fi

# Pi Roam's global AGENTS.md. A file that is already there is left alone.
link_pi() {
  pi_agents="$HOME/.config/pi/AGENTS.md"
  mkdir -p "$HOME/.config/pi"
  if [ -e "$pi_agents" ] && [ ! -L "$pi_agents" ]; then
    echo "Kept your own $pi_agents; $repo/pi/AGENTS.md is not linked." >&2
  else
    ln -sfn "$repo/pi/AGENTS.md" "$pi_agents"
  fi
}

# Resync after `git pull`, in the same mode. GitButler's `but pull` does not run this
# hook; run bootstrap.sh again after it instead.
install_hook() {
  [ -d "$repo/.git/hooks" ] || return 0
  cat > "$repo/.git/hooks/post-merge" <<EOF
#!/bin/sh
"\$HOME/.agents/bootstrap.sh" $mode || echo "agents-config: resync failed; run ~/.agents/bootstrap.sh $mode"
EOF
  chmod +x "$repo/.git/hooks/post-merge"
}

if [ "$mode" = "--pi" ]; then
  if ! command -v dotagents >/dev/null 2>&1; then
    echo "dotagents is missing: npm install --global @sentry/dotagents@3.5.0" >&2
    exit 1
  fi
  # The skills are tracked in this repo: `sync` works offline and keeps those versions, while
  # `install` fetches each source's newest. From $HOME, so mise ignores this repo's mise.toml.
  (cd "$HOME" && dotagents --global sync)
  link_pi
  install_hook
  echo "Done. New Pi sessions see the skills in ~/.agents/skills."
  exit 0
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

# 4. Pi, and the resync hook.
link_pi
install_hook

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
