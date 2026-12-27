{
  inputs,
  pkgs,
  ...
}:

let
  muttoauth2 = pkgs.writeShellApplication {
    name = "muttoauth2";
    runtimeInputs = with pkgs; [
      python3
      mutt
    ];
    text = ''
      python3 ${pkgs.mutt}/share/doc/mutt/samples/mutt_oauth2.py "$@"
    '';
  };
in
{
  imports = [
    ../shared/desktop-home.nix
    ../shared/vim/vim.nix
  ];

  home.packages = with pkgs; [
    nickel
    android-tools

    # vlc

    # tic-80
    youki
    stdenv.cc.cc.lib
    ipmitool
    aegisub
    yarn
    opentofu
    # desmume
    # jetbrains.idea-community
    # melonDS
    # minecraft
    muttoauth2
    # temporary: https://github.com/NixOS/nixpkgs/pull/386738
    # neomutt
    prismlauncher
    # tic-80
    ninja
    restic
    wine
    windows-vm
    winetricks
    zoom-us
  ];

  services.network-manager-applet = {
    enable = true;
  };
  services.gpg-agent = {
    enable = true;
    enableScDaemon = true;
    enableSshSupport = true;
    pinentry.package = pkgs.writeShellScriptBin "pinentry-auto" ''
      case "''${PINENTRY_USER_DATA-}" in
        USE_CURSES=1)
          exec ${pkgs.pinentry-curses}/bin/pinentry-curses "$@"
          ;;
        *)
          exec ${pkgs.pinentry-gnome3}/bin/pinentry-gnome3 "$@"
          ;;
      esac
    '';
    pinentry.program = "pinentry-auto";
  };

  programs.zsh.initContent = ''
    # Herdr shells retain desktop variables even when viewed remotely.
    # Refresh before commands because the agent is shared by all terminals.
    _gpg_refresh_terminal() {
      [[ -t 0 && -n "$TTY" ]] || return 0
      export GPG_TTY="$TTY"
      if [[ -n "''${SSH_CONNECTION-}''${SSH_TTY-}''${HC_TERMINAL_ID-}" ||
            -z "''${DISPLAY-}''${WAYLAND_DISPLAY-}" ]]; then
        export PINENTRY_USER_DATA=USE_CURSES=1
      else
        unset PINENTRY_USER_DATA
      fi
      ${pkgs.gnupg}/bin/gpg-connect-agent --quiet updatestartuptty /bye >/dev/null
    }
    autoload -Uz add-zsh-hook
    add-zsh-hook preexec _gpg_refresh_terminal
    _gpg_refresh_terminal
  '';

  services.pasystray = {
    # tmp
    # enable = true;
  };

  programs.niri.settings = {
    outputs."DP-3" = {
      focus-at-startup = true;
      mode = {
        width = 2560;
        height = 1440;
        refresh = 75.0;
      };
      position = {
        x = 0;
        y = 550;
      };
    };
    outputs."HDMI-A-1" = {
      position = {
        x = 2560;
        y = 0;
      };
      mode = {
        width = 2560;
        height = 1440;
        refresh = 75.0;
      };
      transform = {
        rotation = 90;
      };
    };
  };

  xdg = {
    desktopEntries = {
      # firefox-def = {
      #   name = "Firefox Default Profile";
      #   genericName = "Web Browser";
      #   # exec = "firefox -P default %U";
      #   # terminal = false;
      #   # categories = [ "Application" "Network" "WebBrowser" ];
      #   # mimeType = [
      #   #   "text/html"
      #   #   "text/xml"
      #   #   "application/xhtml+xml"
      #   #   "application/vnd.mozilla.xul+xml"
      #   #   "x-scheme-handler/http"
      #   #   "x-scheme-handler/https"
      #   #   "x-scheme-handler/ftp"
      #   # ];
      # };
    };

    mimeApps = {
      defaultApplications = {
        "text/html" = [ "firefox-def.desktop" ];
        "x-scheme-handler/http" = [ "firefox-def.desktop" ];
        "x-scheme-handler/https" = [ "firefox-def.desktop" ];
        "x-scheme-handler/about" = [ "firefox-def.desktop" ];
        "x-scheme-handler/unknown" = [ "firefox-def.desktop" ];
      };
    };
  };
}
