# Fortnite (Easy Anti-Cheat Linux v2) — setup: FORTNITE.md.
#
# Ported from hilorioze/nixos-dotfiles (MIT, commit a118555, "support easy
# anti-cheat"), which runs the same idea on an Intel + NVIDIA laptop.
#
# EAC v2 wants Secure Boot on, a TPM-measured boot and a kernel + modules signed by
# a key it recognises. Instead of a separate boot entry, the everyday kernel becomes
# Universal Blue's (Bazzite's) prebuilt, ublue-signed one — Bazzite is on Epic's
# tested list. Boot chain, all with the laptop's factory Secure Boot keys:
#
#   firmware (Microsoft 3rd-party CA) -> Debian's shim -> Debian-signed systemd-boot
#   -> ublue kernel (trusted through MOK: `sudo fortnite-setup` enrols the key once)
#
# No key erasing, no Setup Mode, no Lanzaboote: the only BIOS change is turning
# Secure Boot on. NixOS keeps installing its loader entries as usual; Debian's
# systemd-boot reads the same /loader/entries.
{
  config,
  lib,
  pkgs,
  inputs,
  ...
}: let
  # Epic's official Linux launcher (runs games through GE-Proton it downloads
  # itself). From the newer nixpkgs-epic input: the main nixpkgs predates it.
  epicPkgs = import inputs.nixpkgs-epic {
    inherit (pkgs.stdenv.hostPlatform) system;
    config.allowUnfree = true;
  };

  ublue-kernel = pkgs.callPackage ../pkgs/ublue-kernel {};
  debian-signed-boot = pkgs.callPackage ../pkgs/debian-signed-boot.nix {};

  # The ublue kernel signing cert ("O=Universal Blue, CN=ublue kernel"), same file
  # as ublue-os/akmods certs/public_key.der.
  ublueKey = pkgs.fetchurl {
    url = "https://raw.githubusercontent.com/ublue-os/bazzite/02376d81fbba9118f4d760d3456da3d3a0a0a97b/secure_boot.der";
    hash = "sha256-TlxoR0yxM/2JhNlZl2LOzpEAw+bNipcJrqq9hd2ecNE=";
  };

  # One-time: queue the ublue key for MOK enrolment and add a firmware boot entry
  # for shim. Safe to re-run; both steps skip themselves when already done.
  fortniteSetup = pkgs.writeShellApplication {
    name = "fortnite-setup";
    runtimeInputs = with pkgs; [mokutil efibootmgr util-linux coreutils gnugrep];
    text = ''
      [ "$(id -u)" -eq 0 ] || { echo "run with sudo" >&2; exit 1; }

      if mokutil --test-key ${ublueKey} 2>&1 | grep -q "already enrolled"; then
        echo "ublue key: already enrolled"
      else
        echo "ublue key: queueing for enrolment. Pick a one-time password (e.g. universalblue);"
        echo "you type it again in the blue MokManager screen on the next boot."
        mokutil --import ${ublueKey}
      fi

      if efibootmgr | grep -q "NixOS (shim)"; then
        echo "boot entry: 'NixOS (shim)' already exists"
      else
        src=$(findmnt -no SOURCE /boot)
        disk=/dev/$(lsblk -no PKNAME "$src")
        part=$(cat "/sys/class/block/$(basename "$src")/partition")
        efibootmgr --create --disk "$disk" --part "$part" \
          --label "NixOS (shim)" --loader '\EFI\debian\shimx64.efi'
        echo "boot entry: 'NixOS (shim)' created and put first in the boot order"
      fi

      echo
      echo "Next: reboot -> MokManager: Enroll MOK -> Continue -> Yes -> password -> Reboot."
      echo "Then turn Secure Boot on in the BIOS (F2)."
    '';
  };
in {
  boot = {
    kernelPackages = lib.mkForce (pkgs.linuxPackagesFor ublue-kernel);

    # Nothing loads it on demand; without /dev/ntsync Proton falls back to slower sync.
    kernelModules = ["ntsync"];

    # NixOS defaults the Fedora kernel doesn't have.
    initrd.availableKernelModules = {
      pcips2 = lib.mkForce false;
      xhci_pci_prom21 = lib.mkForce false; # xhci_pci serves these controllers
    };

    # EAC reads these from the kernel command line.
    kernelParams = [
      "intel_iommu=on"
      "iommu.passthrough=0" # so iommu=pt is gone from host/virtualization.nix
      "lockdown=integrity"
      "sysctl.kernel.kexec_load_disabled=1"
    ];

    loader.systemd-boot.extraFiles = {
      "EFI/debian/shimx64.efi" = "${debian-signed-boot}/shimx64.efi";
      "EFI/debian/grubx64.efi" = "${debian-signed-boot}/systemd-bootx64.efi"; # shim only starts this name
      "EFI/debian/mmx64.efi" = "${debian-signed-boot}/mmx64.efi";
    };

    # Keep bootctl from re-ordering firmware entries on systemd updates: the
    # "NixOS (shim)" entry fortnite-setup creates has to stay first.
    loader.efi.canTouchEfiVariables = lib.mkForce false;
  };

  # Userspace for the NVIDIA open modules ublue signed with the kernel (same version).
  hardware.nvidia.package = let
    inherit (config.boot.kernelPackages.kernel) nvidia nvidiaSource;
    driver = config.boot.kernelPackages.nvidiaPackages.mkDriver {
      inherit (nvidiaSource) version;
      sha256_64bit = nvidiaSource.hash;
      openSha256 = nvidiaSource.openHash;
      settingsSha256 = nvidiaSource.settingsHash;
      usePersistenced = false;
    };
  in
    lib.mkForce (driver.overrideAttrs (old: {
      passthru = old.passthru // {open = nvidia;}; # the signed modules, not a NixOS build
    }));

  # EAC's service installer writes here and doesn't create the directories.
  systemd.tmpfiles.rules = [
    "d /usr/lib/systemd/system 0755 root root -"
    "d /usr/local/bin 0755 root root -"
  ];

  # The EAC service is an unpatched, self-updating binary (already on in host/programs.nix).
  programs.nix-ld.enable = true;

  environment.systemPackages = [
    fortniteSetup
    epicPkgs.epic-games-launcher
    pkgs.mokutil
    pkgs.sbctl
  ];
}
