# Eden (Nintendo Switch emulator, yuzu/sudachi fork) from the upstream AppImage.
#
# The AppImage uses the uruntime with a DwarFS payload, which appimageTools.extract
# (squashfs only) cannot unpack, so the AppImage's own static runtime extracts it at
# build time. The bundle is sharun-based: it carries its own glibc, Qt and Mesa and
# already looks in /run/opengl-driver for the host NVIDIA Vulkan/EGL drivers, so it
# runs straight from the store with no FHS env. Nothing is patched (dontFixup).
#
# Bump: pick the newest tag at https://git.eden-emu.dev/eden-emu/eden/releases,
#   nix store prefetch-file --hash-type sha256 <AppImage url>
# then update `version` + `hash`.
{
  lib,
  stdenvNoCC,
  fetchurl,
  makeWrapper,
}:
stdenvNoCC.mkDerivation rec {
  pname = "eden";
  version = "0.2.1";

  src = fetchurl {
    url = "https://git.eden-emu.dev/eden-emu/eden/releases/download/v${version}/Eden-Linux-v${version}-amd64-gcc-standard.AppImage";
    hash = "sha256-L65lg5fa8TwRgIKj62XWGmUZlnteIuZmd1a67PYADFo=";
  };

  nativeBuildInputs = [makeWrapper];
  dontUnpack = true;
  dontFixup = true;

  installPhase = ''
    runHook preInstall

    install -m755 $src ./eden.AppImage
    ./eden.AppImage --appimage-extract >/dev/null
    mkdir -p $out/libexec
    cp -r AppDir $out/libexec/eden

    # AppRun derives APPDIR from its own path and picks the binary from ARGV0.
    for bin in eden eden-cli; do
      makeWrapper $out/libexec/eden/AppRun $out/bin/$bin --set ARGV0 $bin
    done

    install -Dm444 $out/libexec/eden/dev.eden_emu.eden.desktop -t $out/share/applications
    install -Dm444 $out/libexec/eden/dev.eden_emu.eden.svg -t $out/share/icons/hicolor/scalable/apps

    runHook postInstall
  '';

  meta = {
    description = "Nintendo Switch emulator derived from yuzu and sudachi";
    homepage = "https://eden-emu.dev";
    license = lib.licenses.gpl3Plus;
    sourceProvenance = [lib.sourceTypes.binaryNativeCode];
    platforms = ["x86_64-linux"];
    mainProgram = "eden";
  };
}
