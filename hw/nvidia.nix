# NVIDIA laptop driver — dGPU-only mux (BIOS: Discrete / dGPU only).
# The RTX 4050 drives the panel directly; niri composites on it, no PRIME copy.
# To go back to hybrid (BIOS Auto): uncomment prime, set finegrained = true,
# and drop the nvidia-drm.fbdev=1 kernel param.
{
  config,
  pkgs,
  lib,
  ...
}: {
  services.xserver.videoDrivers = ["nvidia"];

  boot.kernelParams = ["nvidia-drm.fbdev=1"];

  hardware.nvidia = {
    modesetting.enable = true;

    # Save/restore VRAM across S3. Without this, every resume logs Xid 13
    # on niri/helium/electron and nvidia-drm atomic modeset fails with -11.
    # Fine-grained runtime PM needs PRIME + a live iGPU, so it's off in dGPU-only.
    powerManagement.enable = true;
    powerManagement.finegrained = false;

    # nvidia-powerd: shifts CPU power headroom to the GPU (above the 80 W base TGP).
    dynamicBoost.enable = true;

    # Ada (RTX 4050) — open kernel module.
    open = true;

    nvidiaSettings = true;
    package = config.boot.kernelPackages.nvidiaPackages.stable;

    # Hybrid mux only:
    # prime = {
    #   offload = {
    #     enable = true;
    #     enableOffloadCmd = true;
    #   };
    #   intelBusId = "PCI:0:2:0";
    #   nvidiaBusId = "PCI:1:0:0";
    # };
  };

  # Default ~1 GB shader cache evicts DXVK/vkd3d pipelines, so games
  # recompile shaders every launch. Raise to 10 GB and skip cleanup.
  environment.sessionVariables = {
    __GL_SHADER_DISK_CACHE_SIZE = "10737418240";
    __GL_SHADER_DISK_CACHE_SKIP_CLEANUP = "1";
  };
}
