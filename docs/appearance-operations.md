# Graphical Appearance Operations

This document records the unified graphical appearance policy and its verification steps.

## Active theme policy

Noctalia owns the session's dark/light mode (`Mod+Shift+T` or `noctalia msg theme-mode-toggle`) and propagates changes through `~/.config/noctalia/scripts/sync-system-theme.sh`.

| Area | Active setting |
| --- | --- |
| Noctalia | `Gruvbox` builtin theme; `theme_mode_changed` hook runs `sync-system-theme.sh` |
| Desktop & GTK (`gsettings`) | `org.gnome.desktop.interface` updated dynamically: `prefer-dark` / `Gruvbox-Dark` / `oomox-gruvbox-dark` in dark mode, `prefer-light` / `Gruvbox-Light` / `Adwaita` in light mode |
| Wallpapers | Noctalia `[wallpaper]` switches between `~/Wallpapers/dark` and `~/Wallpapers/light` |
| Zed theme | `"mode": "system"` (`Gruvbox Light Soft` / `Gruvbox Dark Soft`), enforced by `home.activation.zedThemeSettings` |
| Zed icon theme | `"mode": "system"` (`Zed (Default)`) |

Verify current desktop theme state:

```bash
noctalia msg theme-mode-get
gsettings get org.gnome.desktop.interface color-scheme
gsettings get org.gnome.desktop.interface gtk-theme
```

## Rollback

Inspect installed generations:

```bash
nixos-rebuild list-generations
```

To return immediately to the previous generation after a visual regression:

```bash
sudo nixos-rebuild switch --rollback
```

If a graphical session is unusable, reboot and select a known-good NixOS generation from the systemd-boot menu.
