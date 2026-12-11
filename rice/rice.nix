{
  lib,
  pkgs,
  inputs,
  config,
  ...
}: {
  imports = [
    ./niri.nix
    ./nvf.nix
    ./evil-helix.nix
  ];

  gtk = {
    enable = true;
    font = {
      name = "Iosevka Nerd Font";
      package = null; # installed system-wide in host/services.nix
      size = 12;
    };

    iconTheme = {
      name = "Dracula";
      package = pkgs.dracula-icon-theme;
    };

    theme = {
      name = "Adwaita-dark";
      package = pkgs.gnome-themes-extra;
    };

    gtk3 = {
      extraConfig = {
        gtk-application-prefer-dark-theme = 1;
      };
    };

    gtk4 = {
      extraConfig = {
        gtk-application-prefer-dark-theme = 1;
      };
    };
  };

  qt = {
    enable = true;
    platformTheme.name = "gtk3";
    style.name = "adwaita-dark";
  };

  # polkit-kde-agent 6.8+ draws its dialog in QML and segfaults on the
  # QT_STYLE_OVERRIDE=adwaita-dark set above, so every pkexec prompt (e.g. Easy
  # Anti-Cheat's service install) fails with "auth failed". Unset it for the agent only.
  xdg.configFile."systemd/user/niri-flake-polkit.service.d/no-qt-style.conf".text = ''
    [Service]
    UnsetEnvironment=QT_STYLE_OVERRIDE
  '';


  gtk.gtk2.force = true;
  gtk.gtk4.theme = config.gtk.theme;
}
