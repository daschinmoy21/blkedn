# Epic's EAC Linux v2 anti-cheat service, pre-installed the NixOS way.
#
# On first launch EAC tries to install this itself via `systemd-run --user`,
# which dies with 127 on NixOS (FHS binary, no /usr/lib/libsystemd.so.0) and
# surfaces as "Easy Anti-Cheat service installation failed with 13".
# Adapted from nonetrix/nix-cachyos-kernel-eac patches/easyanticheat-eos.patch.
#
# `src` is YOUR copy of EasyAntiCheat_EOS_Setup, captured from a launch attempt
# (Epic doesn't ship it separately, and it must not be committed). See
# FORTNITE.md (step 7) for how to grab it.
{src}: {
  config,
  pkgs,
  ...
}: let
  uid = toString (
    if config.users.users.crimxnhaze.uid != null
    then config.users.users.crimxnhaze.uid
    else 1000
  );

  easyanticheat_eos = pkgs.stdenv.mkDerivation {
    pname = "easyanticheat_eos";
    version = "0.1.7";
    inherit src;
    dontUnpack = true;
    nativeBuildInputs = [pkgs.autoPatchelfHook];
    buildInputs = [pkgs.systemd pkgs.stdenv.cc.cc.lib];
    installPhase = ''
      install -Dm755 $src $out/bin/easyanticheat_eos
    '';
  };
in {
  # Socket-activated: the game connects to @easyanticheat_eos, systemd starts the
  # service for as long as the game runs.
  systemd.sockets.easyanticheat_eos = {
    description = "Easy Anti-Cheat (Epic Online Services) socket";
    wantedBy = ["sockets.target"];
    socketConfig.ListenSequentialPacket = "@easyanticheat_eos";
  };

  systemd.services.easyanticheat_eos = {
    description = "Easy Anti-Cheat (Epic Online Services)";
    requires = ["easyanticheat_eos.socket"];
    startLimitIntervalSec = 10;
    startLimitBurst = 20;
    serviceConfig = {
      ExecStart = "${easyanticheat_eos}/bin/easyanticheat_eos";
      Type = "notify";
      NotifyAccess = "main";
      NonBlocking = "yes";
      TimeoutStartSec = 10;
      # Without this the binary runs as the setup tool, prints usage, exits 1.
      Environment = ["EAC_MODE_SERVICE=1"];
    };
  };

  # Paths EAC's installer checks before deciding it has to install anything.
  systemd.tmpfiles.rules = [
    "d /usr/local/bin 0755 root root -"
    "L+ /usr/local/bin/easyanticheat_eos - - - - ${easyanticheat_eos}/bin/easyanticheat_eos"
    "d /var/lib/easyanticheat_eos 0755 root root -"
    "d /var/lib/easyanticheat_eos/authorizedusers 0755 root root -"
    "f /var/lib/easyanticheat_eos/authorizedusers/${uid} 0644 root root -"
  ];
}
