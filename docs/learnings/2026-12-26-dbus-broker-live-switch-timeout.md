# Why `dbus-broker` Timed Out During a Live NixOS 25.11 → 26.11 Switch

- **Date:** 2026-12-26
- **Tags:** #learning #nixos #systemd #dbus #upgrades

## Symptom
Deploying `denriken` across major releases (`nixos-25.11` → `nixos-26.11`) via `nixos-rebuild switch --target-host denriken --use-remote-sudo` paused for 90 seconds and exited with:
- `Failed to reload dbus-broker.service` (`Reload operation timed out`)
- `switching to system configuration ... failed (status 4)`
- `error: while running command with remote sudo, did you forget to use --ask-elevate-password?`

Despite exit code `4`, the new system generation, GRUB bootloader, and all services (`headscale`, `vaultwarden`, `caddy`, `gatus`, `fail2ban`) were active.

## Root Cause
1. **System bus cannot be restarted live:** NixOS 26.11 switched the default D-Bus daemon from `dbus-daemon` to `dbus-broker`. Killing the system D-Bus daemon mid-boot disconnects PID 1, `logind`, `polkit`, and `networkd`, so NixOS sets `X-StopOnRemoval=false` / reload-only on D-Bus during `switch`.
2. **Daemon mismatch before reboot:** While 25.11's `dbus-daemon` still owned `/run/dbus/system_bus_socket`, `switch-to-configuration` attempted `systemctl reload dbus-broker.service`, which waited 90s for a `dbus-broker` controller that did not own the socket yet.
3. **Misleading `nixos-rebuild-ng` hint:** `switch-to-configuration` returns exit code `4` whenever *any* unit action fails during activation; `nixos-rebuild-ng` wraps any non-zero remote `sudo` exit with the generic `--ask-elevate-password` suggestion.

## Takeaway
- Across major NixOS release jumps (kernel + core daemon swaps like `dbus-daemon` → `dbus-broker`), prefer `nixos-rebuild boot` followed by `reboot` (or reboot once right after `switch`).
- Exit status `4` from `switch-to-configuration` means **"profile & bootloader activated, but at least one systemd unit reload/start failed"** — check `readlink /run/current-system` and `journalctl -u <unit>` rather than chasing `sudo` flags.
