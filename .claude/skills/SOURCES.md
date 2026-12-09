# Third-party skills vendored here

These are community Claude Code skills, copied in (not vendored as a
live marketplace dependency) so this repo's sessions have them without
an install step. None are from Anthropic; none were security-audited
beyond a manual scan for obviously malicious patterns (shell exec,
network calls, credential handling) before copying.

| Skill | Source | License |
|---|---|---|
| `godot-3d-world-building` | [thedivergentai/gd-agentic-skills](https://github.com/thedivergentai/gd-agentic-skills) | LGPL-3.0 |
| `godot-3d-essentials` | [gamedev-skills/awesome-gamedev-agent-skills](https://github.com/gamedev-skills/awesome-gamedev-agent-skills) | Apache-2.0 |
| `level-design` | [gamedev-skills/awesome-gamedev-agent-skills](https://github.com/gamedev-skills/awesome-gamedev-agent-skills) | Apache-2.0 |
| `godot-engine-guide` | [htdt/godogen](https://github.com/htdt/godogen) (originally `engine-guide`) | MIT |

Not included, deliberately:

- **gd-agentic-skills' other ~100 Godot skills** (genres, systems, etc.) —
  out of scope; add individually from `/tmp` clones or re-clone the repo
  if one becomes relevant.
- **alexcmd/godot-toolkit** — its `godot` skill alone would be fine, but
  the repo bundles a `SessionStart` hook (auto-runs on every session) and
  a native C++ Godot editor module (`AgentBridge`) that opens a socket
  server for live code injection from the editor. That's a much larger
  trust/attack surface than a markdown skill, and this project only uses
  a prebuilt Godot binary (no engine build step), so the native module
  isn't usable here anyway. Skipped without installing; ask explicitly
  if you want just its skill text pulled out separately.
- **The rest of the awesome-gamedev-agent-skills marketplace** (~186
  skills across engines/genres/workflows) — only the two above were
  requested; the full marketplace is not vendored.
