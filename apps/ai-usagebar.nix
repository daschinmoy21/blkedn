{...}: {
  # Config for the ai-usagebar CLI (package: pkgs/ai-usagebar.nix, installed in
  # host/programs.nix), which backs the Noctalia "AI Usage" bar plugin.
  # Read-only is fine: the plugin only runs `usage --json` / `vendors --json`.
  # `ai-usagebar account ...` / `settings ...` write this file, so add accounts here.
  # Claude reads ~/.claude/.credentials.json (`claude` login), Codex ~/.codex/auth.json (`codex login`).
  xdg.configFile."ai-usagebar/config.toml".text = ''
    [ui]
    primary = "supergrok"
    overview_vendors = ["anthropic", "openai", "supergrok", "antigravity"]

    [anthropic]
    enabled = true

    [openai]
    enabled = true

    [zai]
    enabled = false

    [openrouter]
    enabled = false

    [supergrok]
    enabled = true

    [commandcode]
    enabled = false

    [antigravity]
    enabled = true
  '';
}
