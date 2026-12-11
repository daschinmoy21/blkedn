{
  config,
  pkgs,
  inputs,
  lib,
  ...
}: {
  programs.noctalia = {
    enable = true;
    # nixpkgs build (cache.nixos.org): shares glibc with the system GL drivers.
    # The flake package pins older nixpkgs (glibc 2.42 vs 2.44) and dies with
    # "eglGetDisplay failed" when it dlopens the drivers.
    package = pkgs.noctalia;
    systemd.enable = true;
    recommendedServices.enable = true;
  };

  # The flake module sets Type=notify, but the nixpkgs build above never sends
  # READY=1, so systemd times out after ~90s and restarts the shell in a loop
  # (bar reloads, apps like helium crash). Drop back to a plain service.
  systemd.user.services.noctalia.serviceConfig.Type = lib.mkForce "simple";
}
