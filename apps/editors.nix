{
  pkgs,
  lib,
  config,
  ...
}: {
  home.packages = with pkgs; [
  ];

  # Neovim is managed by nvf (rice/nvf.nix) — plain nvim here would conflict
  programs.neovim = {
    enable = false;
  };

  programs.vscodium = {
    enable = true;
    package = pkgs.vscodium-fhs;
    profiles.default.extensions = with pkgs.vscode-extensions; [
      alefragnani.project-manager
      asvetliakov.vscode-neovim
      mkhl.direnv
      ecmel.vscode-html-css
      vadimcn.vscode-lldb
      eamodio.gitlens
      jnoortheen.nix-ide
      arrterian.nix-env-selector
      kamadorueda.alejandra
      ndonfris.fish-lsp
      timonwong.shellcheck
      usernamehw.errorlens
      jgclark.vscode-todo-highlight
      vscode-icons-team.vscode-icons
      esbenp.prettier-vscode
      yzhang.markdown-all-in-one
      # Use the system chromium instead of pulling in ungoogled-chromium
      (yzane.markdown-pdf.override {ungoogled-chromium = pkgs.chromium;})
      tomoki1207.pdf
      fill-labs.dependi
      ms-python.python
      charliermarsh.ruff
      ms-python.vscode-pylance
      njpwerner.autodocstring
      rust-lang.rust-analyzer
      tamasfe.even-better-toml
    ];
  };
}
