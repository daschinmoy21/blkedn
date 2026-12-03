# CachyOS' prebuilt NVIDIA open kernel modules for the linux-cachyos-eac kernel.
#
# The EAC kernel has CONFIG_MODULE_SIG_FORCE=y and only trusts its built-in key,
# so a module NixOS builds (nvidia_x11.open) is refused at load time. CachyOS
# builds and signs these alongside the kernel; this unpacks them verbatim — no
# rebuild, strip or re-sign — into the layout boot.extraModulePackages expects.
#
# Pinned to one kernel build (7.3.5-2) and one driver (620.73.04). The userspace
# driver must be EXACTLY nvidiaVersion; gaming/fortnite.nix asserts both.
# CachyOS' mirror only keeps current packages: when the EAC kernel input is bumped,
# bump this too (version/hash from the mirror's cachyos.db).
{
  stdenvNoCC,
  fetchurl,
  zstd,
}: let
  kernelPkgver = "7.3.5-2";
in
  stdenvNoCC.mkDerivation {
    pname = "linux-cachyos-eac-nvidia-open";
    version = kernelPkgver;

    src = fetchurl {
      url = "https://mirror.cachyos.org/repo/x86_64/cachyos/linux-cachyos-eac-nvidia-open-${kernelPkgver}-x86_64.pkg.tar.zst";
      hash = "sha256-HiU8372EjQTFLmm78gefNkCI6oF5v3FtxU/+POnTZb4=";
    };

    nativeBuildInputs = [zstd];

    dontConfigure = true;
    dontBuild = true;
    dontFixup = true; # never touch the signed .ko files

    unpackPhase = ''
      tar --zstd -xf "$src"
    '';

    installPhase = ''
      mkdir -p $out/lib/modules
      cp -a usr/lib/modules/${kernelPkgver}-cachyos-eac $out/lib/modules/
    '';

    passthru = {
      modDirVersion = "${kernelPkgver}-cachyos-eac";
      nvidiaVersion = "620.73.04";
    };
  }
