{
  lib,
  config,
  pkgs,
  ...
}:
with lib;

{

  config = mkIf (config.foxflake.environment.enable && (config.foxflake.environment.type == "plasma" || config.foxflake.environment.type == "steam" || config.foxflake.environment.type == "steamdeck")) {

    services = {
      desktopManager.plasma6.enable = mkDefault true;
      displayManager = {
        sddm = {
          enable = mkDefault true;
          autoNumlock = mkDefault true;
          theme = mkDefault "breeze";
          wayland = {
            enable = mkDefault true;
            compositor = mkDefault "kwin";
          };
        };
        defaultSession = mkDefault "plasma";
      };
    };

    xdg.portal = {
      enable = mkDefault true;
      extraPortals = mkDefault [ pkgs.kdePackages.xdg-desktop-portal-kde ];
      xdgOpenUsePortal = mkDefault true;
    };

    environment = {
      etc."xdg/baloofilerc" = {
        mode = "0644";
        text = ''
          [Basic Settings]
          Indexing-Enabled=false
        '';
      };
      plasma6.excludePackages = with pkgs; [
        kdePackages.plasma-browser-integration
        kdePackages.oxygen
      ];
      systemPackages = [
        pkgs.kdePackages.kalk
        pkgs.kdePackages.qtwebengine
        (pkgs.unstable.tela-circle-icon-theme.overrideAttrs (oldAttrs: {
          dontCheckForBrokenSymlinks = true;
          postInstall = (oldAttrs.postInstall or "") + ''
            if [ -f "$out/share/icons/Tela-circle/scalable/apps/start-here-kde-plasma.svg" ]; then
              rm -f "$out/share/icons/Tela-circle/32/status/start-here.svg" "$out/share/icons/Tela-circle/32/status/start-here-kde-plasma.svg" "$out/share/icons/Tela-circle/32/status/start-here-kde-plasma-symbolic.svg" "$out/share/icons/Tela-circle/32/status/start-here-kde-symbolic.svg" "$out/share/icons/Tela-circle/32/status/start-here-symbolic.svg"
              cp "$out/share/icons/Tela-circle/scalable/apps/start-here-kde-plasma.svg" "$out/share/icons/Tela-circle/32/status/start-here.svg"
              ln -s "start-here.svg" "$out/share/icons/Tela-circle/32/status/start-here-kde-plasma.svg"
              ln -s "start-here.svg" "$out/share/icons/Tela-circle/32/status/start-here-kde-plasma-symbolic.svg"
              ln -s "start-here.svg" "$out/share/icons/Tela-circle/32/status/start-here-kde-symbolic.svg"
              ln -s "start-here.svg" "$out/share/icons/Tela-circle/32/status/start-here-symbolic.svg"
            fi
          '';
        }))
        (pkgs.writeTextDir "share/sddm/themes/breeze/theme.conf.user" ''
          [General]
          background="${config.foxflake.customization.environment.wallpaper}"
        '')
        (pkgs.writeTextFile {
          name = "xdg-desktop-portal-fix";
          destination = "/etc/xdg/autostart/xdg-desktop-portal-fix.desktop";
          text = ''
            [Desktop Entry]
            Type=Application
            Name=XDG desktop portal fix
            Exec=sh -c "systemctl --user restart xdg-desktop-portal"
            OnlyShowIn=KDE;
            NoDisplay=true
            X-KDE-autostart-phase=1
          '';
        })
      ];
    };
    programs = {
      kde-pim.enable = mkOverride 999 false;
      kdeconnect.enable = mkDefault true;
      partition-manager.enable = mkDefault true;
    };

    systemd.user.services = {
      plasma-defaults = {
        description = "Apply plasma global defaults and fix icons path";
        before = [ "plasma-plasmashell.service" ];
        wantedBy = [ "plasma-core.target" ];
        serviceConfig = {
          Type = "oneshot";
          ExecStart = "${pkgs.writeShellScriptBin "plasma-defaults" ''
            #!${pkgs.bash}

            # Fix for plasma taskbar icons paths
            if [ -f ''${HOME}/.config/plasma-org.kde.plasma.desktop-appletsrc ]; then
              ${pkgs.gnused}/bin/sed -i 's/file:\/\/\/nix\/store\/[^\/]*\/share\//file:\/\/\/run\/current-system\/sw\/share\//gi' ''${HOME}/.config/plasma-org.kde.plasma.desktop-appletsrc
            fi

            if [ ! -f "''${HOME}/.config/plasmarc" ]; then
              rm -f "''${HOME}/.config/plasma-org.kde.plasma.desktop-appletsrc"
              cat >"''${HOME}/.config/kdeglobals" <<KDEGLOBALS
            [Icons]
            Theme=${config.foxflake.customization.environment.icon-theme}
            KDEGLOBALS
              cat >"''${HOME}/.config/kscreenlockerrc" <<KSCREENLOCKERRC
            [Greeter]
            WallpaperPlugin=org.kde.image
            
            [Greeter][Wallpaper][org.kde.image][General]
            Image=${config.foxflake.customization.environment.wallpaper}
            KSCREENLOCKERRC
              cat >"''${HOME}/.config/kcminputrc" <<KCMINPUTRC
            [Mouse]
            cursorTheme=${config.foxflake.customization.environment.cursor-theme}
            KCMINPUTRC
              cat >"''${HOME}/.config/ksmserverrc" <<KSMSERVERRC
            [General]
            loginMode=restoreSavedSession
            KSMSERVERRC
              if [ "${toString config.foxflake.environment.autologin}" == "1" ] || [ "${config.foxflake.environment.type}" == "steam" ] || [ "${config.foxflake.environment.type}" == "steamdeck" ]; then
                cat >"''${HOME}/.config/kwalletrc" <<KWALLETRC
            [Wallet]
            Enabled=false
            KWALLETRC
              fi
              cat >"''${HOME}/.config/PlasmaDiscoverUpdates" <<DISCOVERUPDATES
            [Global]
            RequiredNotificationInterval=-1
            DISCOVERUPDATES
              cat >"''${HOME}/.config/powerdevilrc" <<POWERDEVILRC
            [AC][Performance]
            PowerProfile=performance

            [Battery][Performance]
            PowerProfile=balanced
            POWERDEVILRC
            fi
          ''}/bin/plasma-defaults";
        };
        restartIfChanged = false;
      };
      plasma-theme = {
        description = "Apply plasma theme";
        after = [ "plasma-plasmashell.service" ];
        before = [ "plasma-core.target" ];
        wantedBy = [ "plasma-core.target" ];
        serviceConfig = {
          Type = "oneshot";
          ExecStart = "${pkgs.writeShellScriptBin "plasma-theme" ''
            #!${pkgs.bash}

            if [ ! -f "''${HOME}/.config/plasmarc" ]; then
              ${pkgs.kdePackages.plasma-workspace}/bin/plasma-apply-desktoptheme ${config.foxflake.customization.environment.theme}
              ${pkgs.kdePackages.plasma-workspace}/bin/plasma-apply-wallpaperimage -f stretch ${config.foxflake.customization.environment.wallpaper}
              cat >"''${HOME}/.config/plasmarc" <<PLASMARC
            [Theme]
            name=${config.foxflake.customization.environment.theme}
            
            [Wallpapers]
            usersWallpapers=${config.foxflake.customization.environment.wallpaper}
            PLASMARC
            fi
          ''}/bin/plasma-theme";
        };
        restartIfChanged = false;
      };
    };

  };

}
