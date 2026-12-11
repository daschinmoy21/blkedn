# Help is available in the configuration.nix(5) man page
# and in the NixOS manual (accessible by running ‘nixos-help’).
{
  config,
  pkgs,
  inputs,
  lib,
  ...
}: {
  imports = [
    # Include the results of the hardware scan.
    ./hardware-configuration.nix
    ./host/host-configuration.nix
    ./hw/nvidia.nix
    ./hw/sleep.nix
    ./hw/laptop-keyboard.nix
    ./host/virtualization.nix
    ./gaming/fortnite.nix
  ];

  # NOTE: do NOT override openldap here. It sits under easyeffects via
  # lsp-plugins -> php -> php-ldap, so any overrideAttrs on it changes the
  # drv hash and forces easyeffects + friends to rebuild from source.
  # With no overlay, openldap/easyeffects come straight from cache.nixos.org
  # as binaries (tests only run on source builds, so a flaky upstream test
  # can't fail a cached download).
  nixpkgs.overlays = [
    (final: prev: {
      # ponytail: pandas<3.0.0 constraint in sherlock's pyproject.toml; nixpkgs ships pandas 3.0.4
      # remove when sherlock upstream supports pandas 3.x
      # Leaf-only override (sherlock alone rebuilds, nothing else).
      sherlock = prev.sherlock.overridePythonAttrs (old: {
        pythonRelaxDeps = ["pandas"];
      });
      # Prebuilt upstream nightly AppImage (see pkgs/t3code-nightly.nix).
      # Replaces nixpkgs stable `t3code`; no source builds involved.
      t3code-nightly = final.callPackage ./pkgs/t3code-nightly.nix {};
      # Prebuilt upstream AppImage (see pkgs/tldraw-offline.nix).
      tldraw-offline = final.callPackage ./pkgs/tldraw-offline.nix {};
      recordly = final.callPackage ./pkgs/recordly.nix {};
      tern = final.callPackage ./pkgs/tern.nix {};
      # Prebuilt upstream AppImage (see pkgs/eden.nix).
      eden = final.callPackage ./pkgs/eden.nix {};
      aula-f75 = final.callPackage ./pkgs/aula-f75.nix {};
      ai-usagebar = final.callPackage ./pkgs/ai-usagebar.nix {};
      laptop-kbd = final.callPackage ./pkgs/laptop-kbd.nix {};
      # Ahead of nixpkgs (1.0.77). Latest: `curl -fsSL https://x.ai/cli/stable`;
      # hash: nix-prefetch-url https://x.ai/cli/grok-<ver>-linux-x86_64
      # Drop once nixpkgs catches up.
      grok-build = prev.grok-build.overrideAttrs (_: rec {
        version = "1.0.97";
        src = prev.fetchurl {
          url = "https://x.ai/cli/grok-${version}-linux-x86_64";
          hash = "sha256-Naae89TUgOXEyuGZ/gfDnqqWEM96a1In13oi9KK1AnA=";
        };
      });
      # Only the "Iosevka Nerd Font" family that fontconfig/GTK use; drops the
      # Mono and Propo variants (keeps ~380 MiB of 1.1 GiB).
      iosevka-nerd-font = prev.runCommand "iosevka-nerd-font-${prev.nerd-fonts.iosevka.version}" {} ''
        mkdir -p $out/share/fonts/truetype/NerdFonts/Iosevka
        cp ${prev.nerd-fonts.iosevka}/share/fonts/truetype/NerdFonts/Iosevka/IosevkaNerdFont-*.ttf \
          $out/share/fonts/truetype/NerdFonts/Iosevka/
      '';
    })
  ];

  # Bootloader.
  boot.loader.systemd-boot.enable = true;
  boot.loader.systemd-boot.configurationLimit = 5;
  boot.loader.efi.canTouchEfiVariables = true;

  # Use latest kernel.
  boot.kernelPackages = pkgs.linuxPackages;

  boot.kernel.sysctl."net.ipv4.tcp_mtu_probing" = 1;

  # kernel modules for system fan control
  boot.kernelModules = ["nct6775"];

  # Allow different filesystems
  boot.supportedFilesystems = ["ntfs" "exfat" "ext4"];

  # Allow unfree packages
  nixpkgs.config.allowUnfree = true;
  # OnlyOffice still depends on GTK2, marked broken pending removal in 27.05.
  # Keep the exception scoped to GTK2 and retain its deprecation warning.
  nixpkgs.config.problems.handlers."gtk+".broken = "warn";
  # Required before any androidenv composition (Studio's SDK passthru included).
  # Otherwise evaluation throws the Android SDK EULA.
  nixpkgs.config.android_sdk.accept_license = true;

  # allow Insecure Packages
  # electron-40: winboat; electron-36: leftover Electron apps still on that pin
  nixpkgs.config.permittedInsecurePackages = [
    "electron-36.9.5"
    "electron-40.10.5"
  ];

  # enable flakes
  nix.settings.experimental-features = ["nix-command" "flakes"];

  # Enable Home Manager
  home-manager = {
    # also pass inputs to home-manager modules
    extraSpecialArgs = {inherit inputs;};
    users = {
      "crimxnhaze" = import ./home.nix;
    };
    # Allow backups when files conflict
    backupFileExtension = "hm-backup";
  };

  # Some programs need SUID wrappers, can be configured further or are
  # started in user sessions.
  # programs.mtr.enable = true;
  # programs.gnupg.agent = {
  #   enable = true;
  #   enableSSHSupport = true;
  # };

  users.users.crimxnhaze.shell = pkgs.fish;

  # Enable the OpenSSH daemon (for Hadoop localhost SSH).
  services.openssh = {
    enable = true;
    # Localhost + tailnet (tailscale0 is trusted) only; not campus LAN
    openFirewall = false;
    settings = {
      PasswordAuthentication = false;
      PermitRootLogin = "no";
    };
  };

  # Open ports in the firewall.
  # networking.firewall.allowedTCPPorts = [ ... ];
  # networking.firewall.allowedUDPPorts = [ ... ];
  # Or disable the firewall altogether.
  # networking.firewall.enable = false;

  # This value determines the NixOS release from which the default
  # settings for stateful data, like file locations and database versions
  # on your system were taken. It‘s perfectly fine and recommended to leave
  # this value at the release version of the first install of this system.
  # Before changing this value read the documentation for this option
  # (e.g. man configuration.nix or on https://nixos.org/nixos/options.html).
  system.stateVersion = "25.05"; # Did you read the comment?
}
