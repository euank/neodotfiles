{
  config,
  lib,
  pkgs,
  ...
}:

# desktop.nix contains shared configuration for a machine which runs a desktop
# environment. The desktop environment is x11, and the actual window manager is
# managed by home-manager.

{
  imports = [ ./base.nix ];

  nix.settings = {
    extra-substituters = [ "https://rex-rune.cachix.org" ];
    extra-trusted-public-keys = [
      "rex-rune.cachix.org-1:a4YAUumUdnqntmKL5x1x7tg5v6JQ7Th2S8oBIZlO71E="
    ];
  };

  programs.nix-ld.libraries = with pkgs; [
    alsa-lib
    at-spi2-atk
    at-spi2-core
    atk
    cairo
    cups
    dbus
    expat
    fontconfig
    gdk-pixbuf
    glib
    gtk3
    libdrm
    libgbm
    libxkbcommon
    nspr
    nss
    pango
    stdenv.cc.cc
    udev
    libx11
    libxcomposite
    libxdamage
    libxext
    libxfixes
    libxrandr
    libxcb
  ];

  services.displayManager.gdm.enable = true;
  services.displayManager.defaultSession = "niri";
  environment.sessionVariables.XDG_CURRENT_DESKTOP = "niri";
  systemd.services.display-manager.wantedBy = [ "graphical.target" ];

  systemd.services.NetworkManager =
    lib.mkIf
      (config.networking.networkmanager.enable && config.networking.networkmanager.wifi.backend == "iwd")
      {
        after = [ "iwd.service" ];
        wants = [ "iwd.service" ];
      };

  services.xserver.xkb.layout = "us";
  programs.niri.enable = true;
  programs.niri.package = pkgs.niri;
  programs.xwayland.enable = true;

  programs.obs-studio = {
    enable = true;
    plugins = with pkgs.obs-studio-plugins; [
      wlrobs
      obs-pipewire-audio-capture
    ];
  };

  services.syncthing = {
    enable = true;
    openDefaultPorts = true;
    user = "esk";
  };

  services.avahi = {
    enable = true;
    nssmdns4 = true;
  };

  xdg.portal = {
    enable = true;
    extraPortals = [
      pkgs.xdg-desktop-portal-gtk
      pkgs.xdg-desktop-portal-gnome
    ];
    config.niri = {
      default = [
        "gtk"
        "gnome"
      ];
      # gnome has a working window-picker, wlr doesn't, use gnome.
      "org.freedesktop.impl.portal.ScreenCast" = [ "gnome" ];
      "org.freedesktop.impl.portal.RemoteDesktop" = [ "gnome" ];
    };
    config.common.default = [ "*" ];
  };

  hardware.graphics = {
    enable = true;
    enable32Bit = true;
    extraPackages32 = with pkgs.pkgsi686Linux; [ libva ];
  };
  programs.zsh.enable = true;
  qt.enable = true;

  services.gnome.gnome-keyring.enable = true;

  security.rtkit.enable = true;
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    alsa.support32Bit = true;
    jack.enable = true;
    pulse.enable = true;
    wireplumber.enable = true;
  };
  hardware.bluetooth.enable = true;
  services.blueman.enable = true;

  fonts = {
    enableDefaultPackages = false;
    fontconfig.defaultFonts = {
      sansSerif = [
        "DejaVu Sans"
        "Noto Sans CJK JP"
      ];
      serif = [
        "DejaVu Serif"
        "TakaoMincho"
      ];
      monospace = [
        "DejaVu Sans Mono"
        "Noto Sans Mono CJK JP"
      ];
    };
    packages = with pkgs; [
      freefont_ttf
      unifont
      comic-neue
      corefonts
      dejavu_fonts
      hanazono
      kanji-stroke-order-font
      libre-franklin
      meslo-lg
      meslolgs-nf
      migu
      twitter-color-emoji
      noto-fonts
      noto-fonts-cjk-sans
      noto-fonts-color-emoji
      noto-fonts-emoji-blob-bin
      ubuntu-classic
      takao
      hachimarupop
      nerd-fonts.fira-code
      nerd-fonts.droid-sans-mono
    ];
  };

  i18n.defaultLocale = "en_US.UTF-8";
  i18n.inputMethod = {
    enable = true;
    type = "fcitx5";
    fcitx5 = {
      addons = with pkgs; [
        fcitx5-gtk
        fcitx5-mozc
        fcitx5-tokyonight
      ];
      ignoreUserConfig = true;
      waylandFrontend = true;
      settings.globalOptions = {
        Hotkey = {
          EnumerateWithTriggerKeys = "True";
          EnumerateSkipFirst = "False";
        };
        "Hotkey/TriggerKeys" = {
          "0" = "Control+grave";
        };
        "Hotkey/PrevPage" = {
          "0" = "Up";
        };
        "Hotkey/NextPage" = {
          "0" = "Down";
        };
        "Hotkey/PrevCandidate" = {
          "0" = "Shift+Tab";
        };
        "Hotkey/NextCandidate" = {
          "0" = "Tab";
        };
        Behavior = {
          PreeditEnabledByDefault = "True";
          ShowInputMethodInformation = "True";
          CompactInputMethodInformation = "True";
          ShowFirstInputMethodInformation = "True";
          DefaultPageSize = "8";
          PreloadInputMethod = "True";
        };
      };
      settings.inputMethod = {
        "Groups/0" = {
          "Name" = "Default";
          "Default Layout" = "us";
          "DefaultIM" = "mozc";
        };
        "Groups/0/Items/0" = {
          "Name" = "keyboard-us";
          "Layout" = null;
        };
        "Groups/0/Items/1" = {
          "Name" = "mozc";
          "Layout" = null;
        };
        "GroupOrder" = {
          "0" = "Default";
        };
      };
    };
  };

  time.timeZone = "Asia/Tokyo";
  # time.timeZone = "America/Los_Angeles";

  services.udev.packages = [ pkgs.yubikey-personalization ];

  programs.dconf.enable = true;
  programs.ssh.startAgent = false;
  programs.gnupg.agent = {
    enable = true;
    enableSSHSupport = true;
  };
  programs.gnome-disks.enable = true;

  environment.systemPackages = with pkgs; [
    appimage-run
    blueman
    dmenu
    rmenu
    fuzzel
    gnupg
    gparted
    crosspipe
    meslo-lg
    niri
    pcsclite
  ];
}
