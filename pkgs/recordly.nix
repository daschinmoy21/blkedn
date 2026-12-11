# Recordly screen recorder/editor (prebuilt upstream AppImage).
# Modeled on pkgs/tldraw-offline.nix.
#
# Bump: pick the newest tag at https://github.com/webadderall/Recordly/releases,
#   nix store prefetch-file --hash-type sha256 <AppImage url>
# then update `version` + `hash`.
{
  lib,
  appimageTools,
  fetchurl,
  symlinkJoin,
  makeWrapper,
  runCommand,
  asar,
}: let
  pname = "recordly";
  version = "1.4.0";

  src = fetchurl {
    url = "https://github.com/webadderall/Recordly/releases/download/v${version}/Recordly-linux-x64.AppImage";
    hash = "sha256-N7FsQW7plw4BF6mDmr4LfgJPPwLbdn8aYSJSi4RwSkE=";
  };

  contents = appimageTools.extract {inherit pname version src;};

  # Backport the WebGL-first renderer selection from upstream PR #1035.
  # 1.4.0 otherwise chooses WebGPU on Linux and crashes reading _resourceType.
  # Patch the shipped bundle so the fix survives restarts and settings resets.
  patchedContents = runCommand "${pname}-${version}-webgl" {} ''
    cp -a ${contents}/. "$out/"
    chmod -R u+w "$out/resources"
    ${asar}/bin/asar extract "$out/resources/app.asar" app
    substituteInPlace app/dist/assets/modernVideoExporter-*.js \
      --replace-fail \
        '"webgl"===i?["webgl","webgpu"]:"webgpu"===i||"undefined"!=typeof navigator&&"gpu"in navigator?["webgpu","webgl"]:["webgl"]' \
        '"webgpu"===i?["webgpu","webgl"]:["webgl","webgpu"]' \
      --replace-fail \
        'try{if(!(await VideoEncoder.isConfigSupported(e)).supported)return this.lastNativeExportError=' \
        'try{if(!(await VideoEncoder.isConfigSupported(e)).supported&&(e.hardwareAcceleration="prefer-software",!(await VideoEncoder.isConfigSupported(e)).supported))return this.lastNativeExportError='
    # Recordings with a delayed first video frame can yield the incomplete
    # codec name "vp09". Chrome needs a complete VP9 codec string; Recordly's
    # screen recordings use profile 0, 8-bit VP9.
    substituteInPlace app/dist/assets/EditorWindow-*.js \
      --replace-fail \
        'return e===xy?{codec:t.codec_string,codedWidth:t.width' \
        'return e===xy?{codec:t.codec_string==="vp09"?"vp09.00.10.08":t.codec_string,codedWidth:t.width'
    # Keep the Linux HUD at its expanded size. Hover-driven native resizing
    # moves the controls away from the pointer and causes an expand/shrink loop.
    substituteInPlace app/dist-electron/main.cjs \
      --replace-fail 'const eC=860,tC=160,rC=540;' 'const eC=860,tC=680,rC=680;'
    ${asar}/bin/asar pack app "$out/resources/app.asar" \
      --unpack-dir '{node_modules/capturekit,node_modules/ffmpeg-static,node_modules/ffprobe-static,node_modules/uiohook-napi}'
  '';

  fhs = appimageTools.wrapAppImage {
    inherit pname version;
    src = patchedContents;
  };
in
  symlinkJoin {
    name = "${pname}-${version}";
    paths = [fhs];
    nativeBuildInputs = [makeWrapper];

    postBuild = ''
      # Use XWayland for reliable HUD bounds under Niri (upstream issue #891).
      wrapProgram "$out/bin/${pname}" --add-flags "--no-sandbox --ozone-platform=x11"

      mkdir -p "$out/share/applications"
      install -Dm444 "$(ls ${contents}/*.desktop | head -1)" "$out/share/applications/${pname}.desktop"
      sed -i "s|^Exec=.*|Exec=${pname} %U|" "$out/share/applications/${pname}.desktop"

      if [ -d "${contents}/usr/share/icons/hicolor" ]; then
        mkdir -p "$out/share/icons"
        cp -r "${contents}/usr/share/icons/hicolor" "$out/share/icons/"
      fi
    '';

    meta = {
      description = "Screen recorder and editor";
      homepage = "https://github.com/webadderall/Recordly";
      license = lib.licenses.unfree;
      sourceProvenance = [lib.sourceTypes.binaryNativeCode];
      platforms = ["x86_64-linux"];
      mainProgram = "recordly";
    };
  }
