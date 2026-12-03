# Secure Boot via Lanzaboote (signed UKIs, re-signed automatically on every rebuild).
#
# OFF by default: Lanzaboote refuses to install until sbctl keys exist, so this
# must only be flipped after `sudo sbctl create-keys`. Full walkthrough:
# FORTNITE.md. Lanzaboote replaces systemd-boot's installer but the ESP layout
# is still systemd-boot; it only garbage-collects EFI/nixos and EFI/Linux, so the
# CachyOS EAC entry in EFI/cachyos-eac is left alone.
{
  config,
  lib,
  pkgs,
  inputs,
  ...
}: {
  imports = [inputs.lanzaboote.nixosModules.lanzaboote];

  options.blkedn.secureBoot.enable = lib.mkEnableOption "Secure Boot through Lanzaboote (needs sbctl keys in /var/lib/sbctl first)";

  config = lib.mkMerge [
    {
      # sbctl is needed for the key setup before Lanzaboote is turned on.
      environment.systemPackages = [pkgs.sbctl];
    }
    (lib.mkIf config.blkedn.secureBoot.enable {
      boot.loader.systemd-boot.enable = lib.mkForce false;
      boot.lanzaboote = {
        enable = true;
        pkiBundle = "/var/lib/sbctl";
      };
    })
  ];
}
