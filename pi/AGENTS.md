# Agent Notes

- Never print secrets. Before reading a config file that may hold credentials (`~/.config/pi/session-sync.json`, `~/.config/pi/session-sync-setup/`, `auth.json`, `.env`, `.npmrc`), list its keys only, for example `jq -r 'paths(scalars) | map(tostring) | join(".")' file`. Whatever a tool prints is kept in the transcript, and session sync copies it to the other Pi.
- This file is `~/.agents/pi/AGENTS.md` (repo `agents-config`), linked from `~/.config/pi/AGENTS.md`. Skills are declared in `~/.agents/agents.toml` and installed by `~/.agents/bootstrap.sh`; on a Pi server run `~/.agents/bootstrap.sh --pi`, which uses the skill versions tracked in the repo.
