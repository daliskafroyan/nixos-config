# System Configuration Knowledge Base

Living architecture map, decision records, operational runbooks, and systems-engineering notes for Yoran's NixOS fleet.

Mirrored automatically into Obsidian (`~/Documents/Obsidian/hako/nixos/`) on every `./scripts/switch` and `./scripts/deploy` so Syncthing keeps it available on every device without dirtying Git with per-generation logs.

---

## Fleet Topology

```mermaid
flowchart LR
  subgraph tailnet["Headscale Tailnet (tailnet.internal)"]
    nixos["nixos (Laptop)\nUmbriel · Noctalia · Docker 127.0.0.1\nSyncthing · Backup Pull Timer"]
    gaikiken["gaikiken (外気圏 · Home Server)\ntag:server · Jellyfin · Syncthing"]
  end

  subgraph vps["Jakarta VPS (address hidden)"]
    denriken["denriken (電離圏 · Relay & Vault)\nCaddy :443 · Headscale · Vaultwarden · Gatus\nage-encrypted daily snapshots"]
  end

  nixos <-->|"Control plane (hs.yoran.dev)"| denriken
  gaikiken <-->|"Control plane (hs.yoran.dev)"| denriken
  nixos <-->|"WireGuard mesh (:22, :8096, :22000)"| gaikiken
  denriken -->|"rsync over SSH (.tar.zst.age)"| nixos
  nixos -->|"Syncthing (~/Documents)"| gaikiken
```

| Host | Layer | Role | Entrypoint |
| --- | --- | --- | --- |
| `nixos` | Workstation | AMD laptop, Umbriel/Noctalia Wayland desktop, dev & agent tooling | `hosts/nixos/` + `hosts/common/` + `home/yoran.nix` |
| `denriken` (電離圏) | Ionosphere | 2 vCPU / 2 GB Jakarta VPS running Caddy, Headscale, Vaultwarden, Gatus | `hosts/denriken/` |
| `gaikiken` (外気圏) | Exosphere | Home media (Jellyfin) & storage peer on Headscale + Syncthing | Joined via `tag:server` |

---

## How Documentation Is Organized

1. **[`decisions/`](decisions/)** — **Architecture Decision Records (ADRs)**:
   - Short (15–30 line) records of *why* a non-obvious design was chosen, alternatives rejected, and an explicit **`Revisit when:`** trigger so temporary workarounds get re-evaluated instead of calcifying.
   - [0001 — Self-hosted Headscale & Vaultwarden on `denriken`](decisions/0001-self-hosted-headscale-and-vaultwarden-on-denriken.md)
   - [0002 — Docker loopback binding & dedicated bridge pools](decisions/0002-docker-loopback-and-non-overlapping-bridge-pools.md)
   - [0003 — Umbriel with Kanshi output authority & latest kernel tracking](decisions/0003-umbriel-with-kanshi-output-authority-and-kernel-tracking.md)
   - [0004 — Selective flake `follows` & lazy `pkgsUnstable`](decisions/0004-selective-flake-follows-and-lazy-pkgs-unstable.md)

2. **[`learnings/`](learnings/)** — **Root-Cause & Systems Internals Notes**:
   - Postmortems and deep-dive notes captured whenever an unexpected Linux, systemd, networking, or Nix behavior surfaces. Ideal input for periodic review or `learnharness`.
   - [2026-12-26 — Why Docker DNAT bypasses `networking.firewall`](learnings/2026-12-26-docker-dnat-bypasses-nixos-firewall.md)
   - [2026-12-26 — Why `dbus-broker` reload times out across a live 25.11 → 26.11 switch](learnings/2026-12-26-dbus-broker-live-switch-timeout.md)
   - [2026-12-26 — Why HTTP/2 keep-alive dropped Gatus latency from 25 ms to 1 ms](learnings/2026-12-26-http2-keepalive-eliminates-tls-probe-latency.md)
   - [2026-12-26 — Why root Nix GC misses user profiles and `/boot` needs its own cap](learnings/2026-12-26-nix-gcroots-and-boot-esp-budgeting.md)

3. **[`runbooks/`](runbooks/)** — **Day-2 Operations & Recovery**:
   - [Laptop Operations Baseline](runbooks/laptop-operations.md)
   - [Graphical Appearance Operations](runbooks/appearance-operations.md)
   - [Cloudflare Quick Tunnel](runbooks/cloudflare-quick-tunnel.md)
   - [Ticket Worktrees](runbooks/ticket-worktrees.md)

4. **`changelog/<host>.md` (Obsidian vault only: `~/Documents/Obsidian/hako/nixos/changelog/`)**:
   - Automatically prepended by `./scripts/switch` and `./scripts/deploy` using `nvd diff`, linking each NixOS generation to its Git commit and exact package version changes without dirtying the Git working tree.

---

## Periodic Evaluation Workflow

Run `./scripts/sys-review` anytime (e.g. monthly or before a NixOS release bump) to list every active **`Revisit when:`** trigger across `docs/decisions/`, recent learnings, and live disk/boot/GC health.

### Adding a New Decision (`docs/decisions/NNNN-slug.md`)

```markdown
# NNNN: Short Imperative Title

- **Date:** YYYY-MM-DD
- **Hosts:** `nixos` / `denriken`
- **Status:** Active
- **Tags:** #nixos #security
- **Revisit when:** Concrete condition that should trigger re-evaluating this choice

## Context
What problem, constraint, or failure forced a decision.

## Decision
What we configured and where.

## Alternatives Considered
- **Option A:** Why we didn't pick it right now.
```
