# Orca (orca.dev, stablyai/orca): desktop ADE for running coding agents
# (Claude Code, Codex, ...) side by side, each in its own git worktree.
# Not nixpkgs' `orca` (GNOME's screen reader); upstream names the Linux
# binary `orca-ide` for the same reason.
#
# Wraps the official AppImage (Electron), like pkgs/t3code-nightly.nix.
# Installed via `nix profile add ~/blkedn#orca-ide` for now, not in the system.
#
# Update version + hash:
#   nix run nixpkgs#nix-update -- orca-ide --flake --build
{
  lib,
  appimageTools,
  fetchurl,
  symlinkJoin,
  makeWrapper,
}: let
  pname = "orca-ide";
  version = "1.4.306";

  src = fetchurl {
    url = "https://github.com/stablyai/orca/releases/download/v${version}/orca-linux.AppImage";
    hash = "sha256-Uh2W/HTcJ0Zn2JxIKc8+YNfMP8yK2SvJnFqR5zypZmE=";
  };

  contents = appimageTools.extract {inherit pname version src;};

  fhs = appimageTools.wrapType2 {inherit pname version src;};
in
  symlinkJoin {
    name = "${pname}-${version}";
    paths = [fhs];
    nativeBuildInputs = [makeWrapper];

    passthru = {inherit pname version src contents;};

    postBuild = ''
      # The Nix store can't provide Chromium's setuid chrome-sandbox. Electron
      # doesn't know niri as a desktop, so name the keyring backend explicitly
      # (same reasoning as pkgs/t3code-nightly.nix).
      wrapProgram "$out/bin/${pname}" \
        --add-flags "--no-sandbox" \
        --add-flags "--password-store=gnome-libsecret"

      mkdir -p "$out/share/applications"
      install -Dm444 "${contents}/${pname}.desktop" "$out/share/applications/${pname}.desktop"
      substituteInPlace "$out/share/applications/${pname}.desktop" \
        --replace-fail "Exec=AppRun" "Exec=${pname}"
      for size in 16 24 32 48 64 128 256 512; do
        install -Dm444 "${contents}/usr/share/icons/hicolor/''${size}x''${size}/apps/${pname}.png" \
          "$out/share/icons/hicolor/''${size}x''${size}/apps/${pname}.png"
      done
    '';

    meta = {
      description = "Orca, a desktop environment for running coding agents side by side";
      homepage = "https://orca.dev";
      downloadPage = "https://github.com/stablyai/orca/releases";
      changelog = "https://github.com/stablyai/orca/releases/tag/v${version}";
      license = lib.licenses.mit;
      sourceProvenance = [lib.sourceTypes.binaryNativeCode];
      platforms = ["x86_64-linux"];
      mainProgram = pname;
    };
  }
