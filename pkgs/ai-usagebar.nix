# ai-usagebar: multi-provider AI plan usage CLI. Backend for the Noctalia
# "AI Usage" bar plugin (felipeartur/ai-usagebar), which runs it from PATH.
# https://github.com/akitaonrails/ai-usagebar
#
# Not in nixpkgs. Mirrors upstream's nix/package.nix, built from a release tag.
# The plugin follows recent CLI releases (it calls `vendors --json`, added well
# after 1.11.0), so keep this current. Bump from the config root:
#   nix run nixpkgs#nix-update -- ai-usagebar --flake --build
# Config: apps/ai-usagebar.nix.
{
  lib,
  rustPlatform,
  fetchFromGitHub,
  makeWrapper,
  nasm,
  pkg-config,
  procps,
  sqlite,
  xdg-utils,
}:
rustPlatform.buildRustPackage rec {
  pname = "ai-usagebar";
  version = "1.41.0";

  src = fetchFromGitHub {
    owner = "akitaonrails";
    repo = "ai-usagebar";
    tag = "v${version}";
    hash = "sha256-mS5K/IntyuDEsFmsMWtKYhjsS3T3qeRAYsTqS1TsZxA=";
  };

  cargoHash = "sha256-VV7If1vQFufyFHK6C+K9LADLU90FsD7gOGcvSJ4U3wo=";

  # Shells out to /usr/bin/tar, which the sandbox lacks (skipped upstream too).
  checkFlags = ["--skip=claude_desktop::app::tests"];

  nativeBuildInputs = [nasm makeWrapper pkg-config];

  # Newer releases link the system libsqlite3.
  buildInputs = [sqlite];

  postInstall = ''
    # Unix stub that only prints and exits; upstream doesn't ship it either.
    rm -f $out/bin/ai-usagebar-tray
    install -Dm644 config.example.toml $out/share/ai-usagebar/config.example.toml
    for program in ai-usagebar ai-usagebar-tui; do
      wrapProgram $out/bin/$program --prefix PATH : ${lib.makeBinPath [procps xdg-utils]}
    done
  '';

  meta = {
    description = "Multi-provider AI plan usage for bars and the terminal";
    homepage = "https://github.com/akitaonrails/ai-usagebar";
    changelog = "https://github.com/akitaonrails/ai-usagebar/blob/v${version}/CHANGELOG.md";
    license = lib.licenses.mit;
    mainProgram = "ai-usagebar";
    platforms = lib.platforms.linux;
  };
}
