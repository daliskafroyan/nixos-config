# 0004: Selective Flake `follows` and Single Lazy `pkgsUnstable`

- **Date:** 2026-12-26
- **Hosts:** `nixos`, `denriken`
- **Status:** Active
- **Tags:** #nix #flakes #performance #cachix
- **Revisit when:** Upgrading `nixpkgs` to the next NixOS release (`27.05`) — check if `antigravity-ide` and `tuicr` can move from `pkgsUnstable` back to stable `pkgs`

## Context
Full flake evaluation of `nixos` + `denriken` had grown to **146s (`2m26s`)** with **7 separate `nixpkgs` trees** in `flake.lock`:
- `modules/packages.nix` called `import inputs.nixpkgs-unstable { config.allowUnfree = true; }` on top of separate `inputs.nixpkgs-unstable.legacyPackages` references.
- `flake.nix` unconditionally loaded `home-manager` and `sops-nix` into every host (including `denriken`), and `denriken` pulled `nixpkgs-unstable` solely for `vaultwarden` even after `nixos-26.11` caught up to `1.37.5`.
- `claude-code` and `openbot` locked their own `nixpkgs` revisions without needing binary-cache hash parity.

## Decision
1. **Preserve upstream `nixpkgs` ONLY where third-party binary caches depend on exact input hashes:** `noctalia` (`noctalia.cachix.org`), `umbriel` (`umbriel.cachix.org`), `zed` (`zed.cachix.org`), and `llm-agents` (`cache.numtide.com`).
2. **Set `inputs.nixpkgs.follows = "nixpkgs"` on everything else:** `home-manager`, `sops-nix`, `disko`, `helium-browser` (also required for Mesa/`libgbm` ABI match!), `claude-code`, and `openbot`.
3. **Pass one lazy `pkgsUnstable` via `specialArgs`** in `flake.nix` and move `home-manager` + `sops-nix` imports into `hosts/common/default.nix`. Hosts that never reference `pkgsUnstable` (`denriken`) never evaluate `nixpkgs-unstable` (`denriken` eval: **15s**; combined eval: **146s → 102s**).

## Alternatives Considered
- **Forcing `follows = "nixpkgs"` on `umbriel`/`noctalia`/`zed`:** Saves lockfile entries, **but** invalidates upstream Cachix store-path hashes and forces multi-hour local Rust/C++ builds on a laptop.
