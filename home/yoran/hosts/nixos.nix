{ pkgs, ... }:

let
  login1Get = prop:
    "${pkgs.systemd}/bin/busctl get-property org.freedesktop.login1 /org/freedesktop/login1 org.freedesktop.login1.Manager ${prop}";
in
{
  # Chinese (Simplified Pinyin) input; Ctrl+Space toggles it. Umbriel speaks
  # input-method-v2 and text-input-v3, so the Wayland frontend is enough and
  # GTK_IM_MODULE stays unset. The daemon starts with graphical-session.target.
  i18n.inputMethod = {
    enable = true;
    type = "fcitx5";
    fcitx5 = {
      waylandFrontend = true;
      addons = with pkgs; [
        qt6Packages.fcitx5-chinese-addons
        fcitx5-gtk
      ];
      settings.inputMethod = {
        GroupOrder."0" = "Default";
        "Groups/0" = {
          Name = "Default";
          "Default Layout" = "us";
          DefaultIM = "pinyin";
        };
        "Groups/0/Items/0".Name = "keyboard-us";
        "Groups/0/Items/1".Name = "pinyin";
      };
    };
  };

  services.kanshi = {
    enable = true;
    settings = [
      {
        profile.name = "docked";
        profile.outputs = [
          # Laptop panel stays on beside the external monitor.
          # 2880 / 1.75 = 1645 logical px, so the external starts at x = 1645.
          {
            criteria = "eDP-1";
            status = "enable";
            mode = "2880x1800@120Hz";
            scale = 1.75;
            position = "0,0";
          }
          {
            criteria = "*";
            status = "enable";
            scale = 1.0;
            position = "1645,0";
          }
        ];
      }
      # Never matched on hotplug (docked comes first with the same outputs);
      # lid-display below switches to it while the lid is shut.
      {
        profile.name = "docked-lid-closed";
        profile.outputs = [
          {
            criteria = "eDP-1";
            status = "disable";
          }
          {
            criteria = "*";
            status = "enable";
            scale = 1.0;
            position = "0,0";
          }
        ];
      }
      {
        profile.name = "undocked";
        profile.outputs = [
          {
            criteria = "eDP-1";
            status = "enable";
            mode = "2880x1800@120Hz";
            scale = 1.75;
            position = "0,0";
          }
        ];
      }
    ];
  };

  # logind ignores the lid while docked (HandleLidSwitchDocked = "ignore"),
  # so turn the laptop panel off ourselves when the lid shuts, on when it opens.
  systemd.user.services.lid-display = {
    Unit = {
      Description = "Laptop panel off while the lid is closed";
      After = [ "kanshi.service" ];
      PartOf = [ "graphical-session.target" ];
    };
    Service = {
      Restart = "always";
      ExecStart = toString (pkgs.writeShellScript "lid-display" ''
        apply() {
          if [ "$(${login1Get "LidClosed"})" = "b true" ]; then
            ${pkgs.kanshi}/bin/kanshictl switch docked-lid-closed || true
          else
            ${pkgs.kanshi}/bin/kanshictl reload || true
          fi
        }
        apply
        ${pkgs.glib}/bin/gdbus monitor --system --dest org.freedesktop.login1 \
          --object-path /org/freedesktop/login1 |
          while read -r line; do
            case "$line" in *LidClosed*) apply ;; esac
          done
      '');
    };
    Install.WantedBy = [ "graphical-session.target" ];
  };

  # Pull age-encrypted Vaultwarden + Headscale snapshots from denriken into
  # ~/Documents/Backups/denriken so Syncthing replicates them off-laptop too.
  systemd.user.services.denriken-backup-pull = {
    Unit = {
      Description = "Pull age-encrypted backups from denriken";
    };
    Service = {
      Type = "oneshot";
      Restart = "on-failure";
      RestartSec = "10m";
      ExecStart = toString (pkgs.writeShellScript "denriken-backup-pull" ''
        set -euo pipefail
        dest="$HOME/Documents/Backups/denriken"
        install -d -m 0700 "$dest"

        ${pkgs.rsync}/bin/rsync -az \
          --include='denriken-*.tar.zst.age' \
          --exclude='*' \
          --chmod=F600 \
          -e "${pkgs.openssh}/bin/ssh -o BatchMode=yes -o ConnectTimeout=15" \
          denriken:/var/backup/denriken/ "$dest/"

        for f in "$dest"/denriken-*.tar.zst.age; do
          [ -e "$f" ] || continue
          header="$(${pkgs.coreutils}/bin/head -c 21 "$f")"
          if [ "$header" != "age-encryption.org/v1" ]; then
            echo "denriken-backup-pull: invalid age header in $f" >&2
            rm -f "$f"
            exit 1
          fi
        done

        ${pkgs.findutils}/bin/find "$dest" -maxdepth 1 -type f \
          -name 'denriken-*.tar.zst.age' -mtime +60 -delete
      '');
    };
  };

  systemd.user.timers.denriken-backup-pull = {
    Unit = {
      Description = "Daily pull of age-encrypted denriken backups";
    };
    Timer = {
      OnCalendar = "daily";
      Persistent = true;
      RandomizedDelaySec = "15m";
    };
    Install.WantedBy = [ "timers.target" ];
  };
}
