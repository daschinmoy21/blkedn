{
  config,
  pkgs,
  inputs,
  lib,
  ...
}: let
  # Avoid package overrides here when possible — they miss binary caches and rebuild from source.
  system = pkgs.stdenv.hostPlatform.system;
  heliumCdp = pkgs.callPackage ../pkgs/helium-cdp.nix {
    helium = inputs.helium.packages.${system}.default;
  };
in {
  programs.nix-ld = {
    enable = true;
    libraries = with pkgs; [
      alsa-lib
      at-spi2-core
      cairo
      cups
      dbus
      expat
      fontconfig
      freetype
      gdk-pixbuf
      glib
      gtk3
      libappindicator-gtk3
      libdrm
      libgbm
      libglvnd
      libnotify
      libsecret
      libX11
      libxcb
      libXcomposite
      libXcursor
      libXdamage
      libXext
      libXfixes
      libXi
      libxkbcommon
      libXrandr
      libXrender
      libxshmfence
      libXScrnSaver
      libXtst
      mesa
      nspr
      nss
      pango
      stdenv.cc.cc
      systemd
      util-linux
      zlib
    ];
  };

  # See what of these can be put in home-manager
  environment.systemPackages = with pkgs; [
    # system tools
    grok-build
    inputs.llm-agents.packages.${system}.grok-bot
    pulseaudio # provides pactl
    easyeffects # PipeWire audio effects
    alejandra #nix language formatting
    nix-init #tool of building packages
    xarchiver #GTK frontend for 7zip
    dosfstools #create and check V/FAT file systems
    ntfs3g # NTFS handling
    gnumake # 'make' commands
    wev #find keystrokes for wayland compsitor; helpful when altering keybinds
    nix-output-monitor
    nvd
    opencode
    inputs.llm-agents.packages.${system}.claude-code
    # Electron doesn't recognise niri as a DE, so force gnome-libsecret
    # (same fix as t3code-nightly) instead of basic_text store.
    (inputs.llm-agents-desktop.packages.${system}.claude-desktop.override {
      commandLineArgs = "--password-store=gnome-libsecret";
    })
    qemu # Cowork's micro-VM expects qemu-system-x86_64 on PATH
    # Android Studio stable. The FHS wrapper is what lets the emulator's
    # prebuilt binaries start. AVDs and system images are created in the IDE
    # and stored in ~/Android/Sdk. tiling_wm sets
    # _JAVA_AWT_WM_NONREPARENTING so the window maps under niri.
    (androidStudioPackages.override {tiling_wm = true;}).stable
    android-tools # adb and fastboot
    appimage-run

    heliumCdp
    discord
    uv
    virtiofsd
    zed-editor
    code-cursor
    feishin
    chromium
    nyxt

    pear-desktop

    btop
    heroic
    yazi
    obsidian
    element-desktop

    # scripting
    nodejs_22

    # git
    git
    gh
    git-crypt #directory and file encryption
    lazydocker # TUI for host Docker Engine (DOCKER_HOST unset → docker.sock)

    # package managers
    wget
    curl
    pciutils

    # hardware control
    lm_sensors #tool for scanning system fans

    # display shenangians
    xdg-utils
    xwayland-satellite
    cmatrix

    # general use and media

    vlc
    qbittorrent
    nicotine-plus # soulseek client
    picard # music metadata editor
    ani-cli #CLI anime streaming
    youtube-tui
    tukai #terminal touch-typing practice
    sherlock #username checker
    scli #signal client

    # Creative Software

    obs-studio
    #olive-editor #video editor

    ffmpeg #video format converter

    # productivity
    xournalpp #Notetaking
    onlyoffice-desktopeditors # Office Suite

    hoard #CLI Command Organizer
    gtt #google translate tui
    tlrc #simiplified man pages written in rust

    # game/3d tools
    protonup-ng #installed proton GE
    protonup-qt #GUI for managing Proton GE
    winetricks #etxra wine DLLs

    mangohud #process overlay
    lutris

    # styling tools
    catppuccin-cursors.frappeDark
    font-manager
    adwaita-icon-theme
    dracula-icon-theme
    kdePackages.fcitx5-configtool # IME Config tool
    tuigreet

    cloudflare-warp
    spotify
    ncspot

    networkmanagerapplet

    # migrated from nix profile
    localsend
    blanket
    gnome-disk-utility
    mpv
    ripgrep
    socat
    # nightly AppImage (overlay) — replaces nixpkgs stable `t3code`
    t3code-nightly
    # upstream AppImage (overlay, pkgs/tldraw-offline.nix)
    tldraw-offline
    recordly
    tern
    eden
    aula-f75
    # Noctalia "AI Usage" plugin backend (overlay, pkgs/ai-usagebar.nix)
    ai-usagebar
    brave-origin
    winboat
    opencode-desktop
    # hermes-agent pins prompt-toolkit/markdown with ==; our nixpkgs moved past
    # them (3.0.53 / 3.10.3). Drop once llm-agents relaxes these upstream.
    (inputs.llm-agents-desktop.packages.${system}.hermes-desktop.override {
      hermes-agent = let
        hermes = inputs.llm-agents-desktop.packages.${system}.hermes-agent;
      in
        hermes.override {
          hermes-agent-unwrapped = hermes.unwrapped.overridePythonAttrs (old: {
            pythonRelaxDeps = (old.pythonRelaxDeps or []) ++ ["prompt_toolkit" "markdown"];
          });
        };
    })

    # manage / query binary caches (`cachix use …` when experimenting)
    cachix
  ];

  # Login redirects use sand:// (and grokbot://). The desktop file already
  # declares both; this makes the mapping survive first-launch registration.
  xdg.mime.defaultApplications = {
    "x-scheme-handler/sand" = "grok-bot.desktop";
    "x-scheme-handler/grokbot" = "grok-bot.desktop";
  };

  # Claude Desktop Cowork: the app probes these hard-coded FHS paths at startup
  # (no env overrides) and ignores its bundled virtiofsd. /dev/kvm access comes
  # from the kvm group in host/user-settings.nix.
  systemd.tmpfiles.rules = [
    "L+ /usr/share/OVMF/OVMF_CODE_4M.fd - - - - ${pkgs.OVMF.firmware}"
    "L+ /usr/share/OVMF/OVMF_VARS_4M.fd - - - - ${pkgs.OVMF.variables}"
    "L+ /usr/libexec/virtiofsd - - - - ${pkgs.virtiofsd}/bin/virtiofsd"
  ];
  boot.kernelModules = ["vhost_vsock"];

  # Enable programs defined by Home Manager modules.

  programs = {
    fish.enable = true;
    # Installs KDE Connect and opens its TCP/UDP ports (1714-1764).
    kdeconnect.enable = true;
    direnv = {
      enable = true;
      direnvrcExtra = ''

        echo "loaded direnv!"
      '';
    };
    coolercontrol.enable = true;

    steam.enable = true;
    steam.gamescopeSession.enable = true;
    gamemode.enable = true;

    dconf.enable = true;
    xfconf.enable = true; #allow Thunar configs
    thunar = {
      enable = true;
      plugins = [
        pkgs.thunar-volman
        pkgs.thunar-archive-plugin
      ];
    };

    # Use the nixpkgs-packaged Niri instead of the flake-provided variants.
    niri.enable = true;
    niri.package = pkgs.niri;
  };

  # Binary caches — prefer substitutes over local source builds.
  # Keys verified via https://app.cachix.org/api/v1/cache/<name>
  # flake.nix nixConfig mirrors this for pre-rebuild `nix` CLI usage.
  nix.settings = {
    # Keep rebuilds from OOMing 16G boxes (was auto / all cores)
    max-jobs = 1;
    cores = 4;

    # Prefer downloads; don't rebuild when a signed substitute exists
    always-allow-substitutes = true;
    builders-use-substitutes = true;
    max-substitution-jobs = 32;
    http-connections = 64;

    substituters = [
      # Official (must stay present)
      "https://cache.nixos.org"

      # Flake inputs / desktop stack
      "https://noctalia.cachix.org" # noctalia shell (cachix branch)
      "https://niri.cachix.org" # niri-flake
      "https://nvf.cachix.org" # notashelf/nvf
      "https://notashelf.cachix.org" # related nvf deps
      "https://zen-browser.cachix.org" # zen-browser-flake
      "https://kevinpita.cachix.org" # herdr-nix
      "https://ezkea.cachix.org" # AAGL / game launchers

      # Community / heavy rebuilds
      "https://nix-community.cachix.org" # home-manager & community pkgs
      "https://cache.nixos-cuda.org" # NVIDIA/CUDA (replaces cuda-maintainers.cachix.org)
      "https://nix-gaming.cachix.org" # steam/proton adjacent
      "https://nixpkgs-wayland.cachix.org" # wayland packages
      "https://numtide.cachix.org" # numtide tooling
      "https://cache.numtide.com" # llm-agents.nix
      "https://codex-desktop-linux.cachix.org" # codex-desktop-linux
      "https://helix.cachix.org" # helix / evil-helix related
      "https://devenv.cachix.org" # devenv
      "https://chaotic-nyx.cachix.org" # large prebuild set
    ];

    trusted-public-keys = [
      "cache.nixos.org-1:6NCHdD59X431o0gWypbMrAURkbJ16ZPMQFGspcDShjY="

      "noctalia.cachix.org-1:pCOR47nnMEo5thcxNDtzWpOxNFQsBRglJzxWPp3dkU4="
      "niri.cachix.org-1:Wv0OmO7PsuocRKzfDoJ3mulSl7Z6oezYhGhR+3W2964="
      "nvf.cachix.org-1:GMQWiUhZ6ux9D5CvFFMwnc2nFrUHTeGaXRlVBXo+naI="
      "notashelf.cachix.org-1:VTTBFNQWbfyLuRzgm2I7AWSDJdqAa11ytLXHBhrprZk="
      "zen-browser.cachix.org-1:z/QLGrEkiBYF/7zoHX1Hpuv0B26QrmbVBSy9yDD2tSs="
      "kevinpita.cachix.org-1:Cu9UtCDSfDq3/WDnI7N1N/LzAh90SPS+1R+nWao/hz0="
      "ezkea.cachix.org-1:ioBmUbJTZIKsHmWWXPe1FSFbeVe+afhfgqgTSNd34eI="

      "nix-community.cachix.org-1:mB9FSh9qf2dCimDSUo8Zy7bkq5CX+/rkCWyvRCYg3Fs="
      "cache.nixos-cuda.org:74DUi4Ye579gUqzH4ziL9IyiJBlDpMRn9MBN8oNan9M="
      "nix-gaming.cachix.org-1:nbjlureqMbRAxR1gJ/f3hxemL9svXaZF/Ees8vCUUs4="
      "nixpkgs-wayland.cachix.org-1:3lwxaILxMRkVhehr5StQprHdEo4IrE8sRho9R9HOLYA="
      "numtide.cachix.org-1:2ps1kLBUWjxIneOy1Ik6cQjb41X0iXVXeHigGmycPPE="
      "niks3.numtide.com-1:DTx8wZduET09hRmMtKdQDxNNthLQETkc/yaX7M4qK0g="
      "codex-desktop-linux.cachix.org-1:nX/xy6AdK9hQE24A8ALGjkCKj2ObFmcnemiL5Cid4nk="
      "helix.cachix.org-1:ejp9KQpR1FBI2onstMQ34yogDm4OgU2ru6lIwPvuCVs="
      "devenv.cachix.org-1:w1cLUi8dv3hnoSPGAuibQv+f9TZLr6cv/Hm9XgU50cw="
      "chaotic-nyx.cachix.org-1:HfnXSw4pj95iI/n17rIDy40agHj12WfF+Gqk6SonIT8="
    ];
  };
}
