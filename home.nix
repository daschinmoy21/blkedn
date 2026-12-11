{
  config,
  pkgs,
  inputs,
  lib,
  ...
}: {
  home.username = "crimxnhaze";
  home.homeDirectory = "/home/crimxnhaze";

  imports = [
    ./rice/rice.nix
    ./apps/apps.nix
    ./hw/hw.nix
    inputs.codex-desktop-linux.homeManagerModules.default
  ];

  home.stateVersion = "25.05";

  # Allow unfree packages
  nixpkgs.config.allowUnfree = true;

  home.packages = with pkgs; [
    eog
    pinta
    inputs.antigravity-nix.packages.${pkgs.stdenv.hostPlatform.system}.default
    inputs.antigravity-nix.packages.${pkgs.stdenv.hostPlatform.system}.google-antigravity-cli

    inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}.codex
    inputs.delta.packages.${pkgs.stdenv.hostPlatform.system}.delta

    # migrated from nix profile
    fastfetch
    file-roller
    github-copilot-cli
    witr
    ytmdesktop

    # external flake packages (llm-agents → cache.numtide.com)
    inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}.ccusage
    inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}.omp
    inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}.herdr
    inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}.herdr-app # desktop app (wraps herdr-core)
    inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}.pi
  ];

  programs.codexDesktopLinux = {
    enable = true;
    cliPackage = inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}.codex;
    remoteControl.enable = true;
  };

  home.sessionPath = [
    "$HOME/.local/bin"
    "$HOME/.npm-global/bin"
  ];

  home.sessionVariables = {
    STEAM_EXTRA_COMPAT_TOOLS_PATHS = "\${HOME}/.steam/root/compatibilitytools.d";
  };

  programs.home-manager.enable = true;
}
