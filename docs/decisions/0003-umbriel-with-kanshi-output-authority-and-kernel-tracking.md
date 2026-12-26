# 0003: Umbriel + Kanshi Output Authority, `linuxPackages_latest`, and `/boot` Cap

- **Date:** 2026-12-26
- **Hosts:** `nixos`
- **Status:** Active
- **Tags:** #desktop #hardware #wayland #umbriel #kernel #boot
- **Revisit when:** NixOS stable's default LTS kernel is `>= 6.18` / confirmed free of AMD DCN 3.5 `s2idle` soft-locks

## Context
1. **AMD DCN 3.5 suspend bug:** Kernel 6.12 soft-locked a CPU in `dc_dmub_srv_apply_idle_power_optimizations` during `s2idle`, keeping the laptop hot in a bag. Tracking `pkgs.linuxPackages_latest` solved suspend, **but** frequent kernel bumps combined with 30-day Nix GC retention risked overflowing the small **256 MiB** `/boot` ESP (which reached 56% usage with no boot-entry cap).
2. **Multi-monitor layout conflict:** `dotfiles/umbriel/config.toml` had a static `position = [1920, 0]` workaround on `eDP-1` from before `lid-display` existed, while `home/yoran/hosts/nixos.nix` configured Kanshi with `eDP-1` on the left at `0,0` and external `*` at `1645,0`.

## Decision
1. Keep `boot.kernelPackages = pkgs.linuxPackages_latest` in `hosts/nixos/default.nix`, paired with `boot.loader.systemd-boot.configurationLimit = 8` and `editor = false` in `modules/system.nix` (protecting both `/boot` space and physical boot-menu integrity).
2. Make **Kanshi + `lid-display.service`** (`home/yoran/hosts/nixos.nix`) the single source of truth for output coordinates (`docked`, `docked-lid-closed`, `undocked`), keeping only `mode` and `scale = 1.75` in `dotfiles/umbriel/config.toml`.
3. Exclude both compositors (`^(niri|umbriel)$`) from `earlyoom` so memory pressure kills runaway build/agent processes instead of tearing down the Wayland session.

## Alternatives Considered
- **Enlarging `/boot` ESP:** Risky live NVMe repartitioning when 8 boot generations easily cover rollbacks while older store generations remain activatable once booted.
- **Static Umbriel output positions without Kanshi:** Cannot dynamically disable `eDP-1` and shift external monitor to `(0,0)` on lid close while `HandleLidSwitchDocked = "ignore"`.
