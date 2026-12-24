{
  pkgs,
  lib,
  inputs,
  ...
}: {
  home.packages = with pkgs; [
    inputs.zen-browser.packages.${pkgs.stdenv.hostPlatform.system}.default
  ];

  # Pages start in vi normal mode. The URL prompt is not a web-buffer,
  # so it stays typeable without pressing i first.
  xdg.configFile."nyxt/config.lisp".text = ''
    (define-configuration web-buffer
      ((default-modes (pushnew 'nyxt/mode/vi:vi-normal-mode %slot-value%))))
  '';
}
