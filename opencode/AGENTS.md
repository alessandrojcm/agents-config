# Agent Notes

## Opencode configuration

- Machine-only settings, such as the YNAB MCP server, go in the gitignored `opencode.json` next to the tracked `opencode.jsonc`; OpenCode merges both. Use `{env:HOME}` instead of absolute home paths in tracked config.
- This directory is `~/.agents/opencode` (repo `agents-config`), symlinked from `~/.config/opencode`. Skills are declared in `~/.agents/agents.toml` and installed with `dotagents install` (pinned in `~/.agents/mise.toml`); `~/.agents/bootstrap.sh` sets up a new machine and resyncs an existing one (`mise run agents-sync`). Keep `agents = ["opencode"]` because the `claude` target in dotagents 3.5.0 replaces `~/.claude/skills` with a symlink.
- All agents, including `build`, are declared as `[[subagents]]` in `~/.agents/agents.toml`. Edit the source in `~/.agents/subagents/agents/<id>.md`: the full OpenCode V2 agent file (frontmatter plus prompt body) is embedded, indented, under `dotagents_native.opencode`, then `dotagents install` writes it to `~/.config/opencode/agents/` (generated and gitignored). Do not put agent sources under a `.opencode/` folder, because GitButler does not track it. Verify with `opencode debug agents --standalone`; `build` has access to every MCP tool.
- When migrating an agent from legacy `agent` to native `agents`, move its entire definition; a native entry replaces the same legacy entry, including its prompt and permissions.
- Keep build on OpenAI Sol; use OpenCode Go for specialist subagents rather than Ollama or expensive OpenRouter frontier models.
- This repo customizes opencode itself; changes to `opencode.json`, plugins, skills, commands, prompts, or `tools/*.ts` require quitting and restarting opencode before the running session sees them.
- Configure local OpenCode plugins by their directory (for example, `./plugins/astgrep`), not an `index.ts` entrypoint file.
- Shared-server plugins see the server's environment, not the launching TUI's Herdr variables. Configure `herdr-worktrees.options.socketPath` for shared-server `/worktree` support; without it, the bridge requires inherited Herdr pane context.
- Use built-in `websearch` (configured with Exa) and `webfetch` for documentation research; do not add Exa or Context7 MCP servers or tool permissions for them.
- Delegate repository discovery, literal text, and syntactic structure to the combined `indexer`; `docs` owns external research and `browser` owns runtime browser evidence. Build owns implementation and verification.
- Keep child workers non-orchestrating. Specialist subagents deny file edits and structural replacements; docs/indexer also deny shell execution. Browser shell execution requires approval for Playwriter workflows and is not a filesystem sandbox. Build workers retain implementation access and receive non-overlapping scopes.
- Direct shell `ast-grep` usage is intentionally guarded; use the `astgrep_*` tools instead. `astgrep_replace` previews by default and only modifies files when called with `apply: true`.
- Keep ast-grep tool guidance aligned between `plugins/astgrep/index.ts` and `~/.agents/subagents/agents/{build,indexer}.md`: build may apply verified rewrites; indexer uses read-only structural tools and reports candidates without invoking replacement tools.
- `plugins/astgrep/index.ts` is an OpenCode V2 `Plugin.define` plugin using `ctx.tool.transform`; register its tools in the `astgrep` namespace to preserve names such as `astgrep_pattern`.
- Do not add an `@opencode/plugin` or `@opencode-ai/plugin` dependency for local plugins: OpenCode provides the plugin runtime.
- In local Effect plugins, import runtime schema values (for example, `Worktree`) from `@opencode/plugin/effect`, not `@opencode/schema`, so they share the server's Effect runtime.
