# From hilorioze/nixos-dotfiles (MIT), packages/ublue-kernel at a118555. Used by gaming/fortnite.nix.
{
  # keep-sorted start
  fetchurl,
  lib,
  libarchive,
  stdenv,
  writers,
  # keep-sorted end
  # what the kernel is built with; nixos checks it before enabling what depends on it
  features ? {
    efiBootStub = true;
    ia32Emulation = true;
    netfilterRPFilter = true; # Fedora: CONFIG_IP_NF_MATCH_RPFILTER=m; the firewall asserts on it
  },
  ...
}: let
  sources = lib.importJSON ./sources.json;
in
  stdenv.mkDerivation (finalAttrs: {
    pname = "ublue-kernel";

    version = "${finalAttrs.passthru.modDirVersion}+nvidia-${sources.nvidia.version}";

    srcs = let
      fetchLayer = image: digest:
        fetchurl {
          name = "${image}.tar.gz";
          url = "https://ghcr.io/v2/ublue-os/${image}/blobs/sha256:${digest}";

          sha256 = digest;

          curlOptsList = [
            "--header"
            "Authorization: Bearer QQ==" # ghcr wants a token even for public images, but accepts any
          ];
        };
    in [
      (fetchLayer "akmods" sources.kernel.layerDigest)
      (fetchLayer "akmods-nvidia-open" sources.nvidiaModules.layerDigest)
    ];

    sourceRoot = ".";

    outputs = [
      "out" # the first output is the default one
      "nvidia"
    ];

    nativeBuildInputs = [libarchive];

    installPhase = ''
      runHook preInstall

      release=${finalAttrs.passthru.modDirVersion}
      modules=lib/modules/$release

      bsdtar --extract --file kernel-rpms/kernel-core-$release.rpm
      bsdtar --extract --file kernel-rpms/kernel-modules-$release.rpm
      bsdtar --extract --file rpms/kmods/kmod-nvidia-$release-${sources.nvidia.version}-*.rpm

      install -D --mode=644 $modules/vmlinuz $out/${finalAttrs.passthru.target}
      install -D --mode=644 $modules/config $out/config

      mkdir --parents $out/$modules $nvidia/$modules

      cp --recursive $modules/kernel $modules/modules.{order,builtin,builtin.modinfo} $out/$modules
      cp --recursive $modules/extra/nvidia $nvidia/$modules

      # Newer nixpkgs' module aggregator concatenates modules.cer and a .ko.cer for every
      # module missing from modules.order (certificates it embeds when it rebuilds a
      # kernel image itself). Fedora's modules.order skips some in-tree modules too.
      # This kernel is prebuilt and never rebuilt, so empty placeholders are enough.
      touch $out/$modules/modules.cer
      find $out/$modules $nvidia/$modules -name '*.ko*' ! -name '*.ko.cer' -print0 \
        | while IFS= read -r -d "" ko; do touch "''${ko%.ko*}.ko.cer"; done

      runHook postInstall
    '';

    # keep the signed modules intact
    dontStrip = true;
    dontPatchELF = true;

    passthru = {
      inherit features stdenv;

      buildDTBs = false; # x86, no device trees; newer nixpkgs reads this

      nvidiaSource = sources.nvidia;

      modDirVersion = sources.kernel.version;

      target = "bzImage"; # x86_64; nixpkgs 26.11 dropped hostPlatform.linux-kernel

      kernelAtLeast = lib.versionAtLeast sources.kernel.version;
      kernelOlder = lib.versionOlder sources.kernel.version;

      configfile = "${finalAttrs.finalPackage}/config";

      # the systemd initrd includes `kmod` only for kernels with modules
      config = {
        isSet = option: option == "MODULES";
        isYes = option: option == "MODULES";
      };

      updateScript = writers.writePython3 "update-ublue-kernel" {
        doCheck = false; # treefmt lints the script with ruff
      } (builtins.readFile ./update-ublue-kernel.py);
    };

    meta = {
      description = "Kernel and modules signed by Universal Blue";
      homepage = "https://github.com/ublue-os/akmods";

      license = lib.licenses.gpl2Only;
      sourceProvenance = [lib.sourceTypes.binaryNativeCode];

      platforms = ["x86_64-linux"];
    };
  })
