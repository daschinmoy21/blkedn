# Fortnite (Easy Anti-Cheat Linux v2) — a separate, CachyOS-signed boot entry
# with the RTX 4050 working. Setup walkthrough (Secure Boot included): FORTNITE.md.
#
# EAC v2 only starts the game when the boot chain (boot manager + kernel + every
# loaded module) is signed by a key on Epic's list, Secure Boot is on and the TPM
# measured it. A NixOS-built kernel can't pass, so this uses
# nonetrix/nix-cachyos-kernel-eac: CachyOS' prebuilt, signed 7.3.x-cachyos-eac
# kernel booted through CachyOS' signed systemd-boot from its own firmware entry.
# Normal generations are untouched; you only boot the EAC entry to play.
#
# NVIDIA: the EAC kernel only loads modules CachyOS signed at build time, so the
# NixOS-built nvidia module is swapped for CachyOS' signed
# linux-cachyos-eac-nvidia-open (pkgs/cachyos-eac-nvidia-open.nix), and the
# userspace driver is pinned to the exact same version (620.73.04).
{
  config,
  lib,
  pkgs,
  inputs,
  ...
}: let
  eacNvidiaModules = pkgs.callPackage ../pkgs/cachyos-eac-nvidia-open.nix {};

  # Userspace for the signed modules above. Built from the normal kernel's
  # package set: only the userspace outputs are used, its own .open module never is.
  eacNvidiaDriver = pkgs.linuxPackages.nvidiaPackages.mkDriver {
    version = "620.73.04";
    sha256_64bit = "sha256-tfLi1dqENbMlOTBAFbib9+si/grsjNaQW3puip+bjxs=";
    openSha256 = "sha256-+GPU2bXC/QWZTt0eH3dTvI0bMAta1GCdU2WFI4E4LWE=";
    settingsSha256 = "sha256-Wrv0F7Eo9X/0Xv5DclI9aIe3FcRtbu9okQJuWBjL8es=";
    persistencedSha256 = "sha256-QOndl1q7veD5aB6AfEe0/K2QHR8+ftLsei/aQrUCN3Q=";
  };

  specName = config.cachyos-eac.specialisationName;

  # Copy the current EAC kernel/initrd to the ESP, ask systemd-boot to pick the
  # EAC entry once, and reboot into the CachyOS-signed boot manager once.
  fortniteBoot = pkgs.writeShellScriptBin "fortnite-boot" ''
    set -eu
    [ "$(id -u)" -eq 0 ] || { echo "run with sudo" >&2; exit 1; }
    cachyos-eac-install
    # Lanzaboote owns loader.conf, so its default is a NixOS entry; this makes the
    # CachyOS systemd-boot pick "CachyOS (EAC)" for the next boot only.
    ${pkgs.systemd}/bin/bootctl set-oneshot cachyos-eac.conf \
      || echo "note: pick 'CachyOS (EAC)' in the boot menu yourself" >&2
    exec cachyos-eac-boot-once "$@"
  '';
in {
  imports =
    [inputs.nix-cachyos-kernel-eac.nixosModules.cachyos-eac]
    ++ lib.optional (inputs ? eacSetup)
    (import ./easyanticheat-eos.nix {src = inputs.eacSetup + "/EasyAntiCheat_EOS_Setup";});

  # True only inside the EAC specialisation, so other modules can opt out
  # (host/virtualization.nix drops iommu=pt, which EAC rejects).
  options.blkedn.eacSession = lib.mkOption {
    type = lib.types.bool;
    default = false;
    internal = true;
  };

  config = {
    nixpkgs.overlays = [inputs.nix-cachyos-kernel-eac.overlays.pinned];

    cachyos-eac.enable = true;

    # Already on in host/programs.nix; required so EAC's helper resolves libsystemd.
    programs.nix-ld.enable = true;

    environment.systemPackages = [fortniteBoot];

    specialisation.${specName}.configuration = {config, ...}: {
      blkedn.eacSession = true;

      # hw/nvidia.nix stays in effect (PRIME offload, power management, open
      # modules); only the driver build is swapped.
      hardware.nvidia.package = lib.mkForce eacNvidiaDriver;

      # Beats both hardware.nvidia's [ nvidia_x11.open ] and the cachyos-eac
      # module's mkForce [] (priority 50): signed CachyOS modules only.
      boot.extraModulePackages = lib.mkOverride 40 [eacNvidiaModules];

      assertions = [
        {
          assertion = eacNvidiaModules.modDirVersion == config.boot.kernelPackages.kernel.modDirVersion;
          message = ''
            fortnite: signed NVIDIA modules are for ${eacNvidiaModules.modDirVersion}, but the
            EAC kernel is ${config.boot.kernelPackages.kernel.modDirVersion}. The
            nix-cachyos-kernel-eac input moved; bump pkgs/cachyos-eac-nvidia-open.nix
            (and the driver in gaming/fortnite.nix) to match, or roll the input back.
          '';
        }
        {
          assertion = eacNvidiaDriver.version == eacNvidiaModules.nvidiaVersion;
          message = "fortnite: NVIDIA userspace ${eacNvidiaDriver.version} != signed modules ${eacNvidiaModules.nvidiaVersion}.";
        }
      ];
    };
  };
}
