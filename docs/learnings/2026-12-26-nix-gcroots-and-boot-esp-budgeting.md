# Why Root Nix GC Misses User Profiles and `/boot` Needs Its Own Cap

- **Date:** 2026-12-26
- **Tags:** #learning #nix #storage #systemd-boot #gc

## Symptom
1. Even with `nix.gc = { automatic = true; options = "--delete-older-than 30d"; };` enabled in NixOS, `/nix/var/nix/gcroots/auto` still pinned system/home closures from 5+ months earlier.
2. `/boot` (256 MiB FAT32 ESP) reached 56% capacity well inside the 30-day GC window.

## Root Cause
1. **Per-user GC roots are separate from `/nix/var/nix/profiles/system`:**
   - Root's `nix-gc.service` expires generations of the system profile, **not** user profiles under `~/.local/state/nix/profiles/{profile,home-manager}-*-link`, nor stray `result` symlinks created by `nix build` / `nixos-rebuild build`.
   - Switching from standalone Home Manager to the NixOS Home Manager module orphaned `~/.local/state/nix/profiles/home-manager-{1..6}-link` forever until manually deleted.
2. **`/boot` capacity scales with *unique kernels*, not days:**
   - Each distinct kernel + initrd pair copied to `/boot/EFI/nixos/` costs ~60–90 MiB. Under `linuxPackages_latest`, 3–4 kernel releases in a single month can exceed a 256 MiB ESP even while `/` has 200+ GiB free.

## Takeaway
- Always pair `linuxPackages_latest` (or small `<= 512 MiB` ESPs) with `boot.loader.systemd-boot.configurationLimit = 8`.
- Periodically check `ls -la /nix/var/nix/gcroots/auto` (or run `./scripts/sys-review`) and run user-level `nix-collect-garbage --delete-older-than 30d` alongside root GC.
