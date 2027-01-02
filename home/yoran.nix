{ config, inputs, lib, pkgs, username, hostName ? null, ... }:

let
  hostImports =
    if hostName != null then
      let
        hostModulePath = ./yoran/hosts + "/${hostName}.nix";
      in
      lib.optional (builtins.pathExists hostModulePath) hostModulePath
    else
      [ ];

  # widnyana's agent prompts (design-graph notes, imported by ~/.claude/CLAUDE.md).
  # Fetched rather than copied: the repo has no license.
  widnyanaDotfiles = pkgs.fetchFromGitHub {
    owner = "widnyana";
    repo = "dotfiles";
    rev = "c684256a974a4faf08eca30b350318b3cc45f46a";
    hash = "sha256-gUmnhj5qufD3pWgdz10KwrTFFwzsdLxi8I23FINDxBA=";
  };

in
{
  imports = hostImports;

  home.username = username;
  home.homeDirectory = "/home/${username}";
  home.stateVersion = "25.11";

  xdg.enable = true;
  xdg.mimeApps = {
    enable = true;
    defaultApplications = {
      "x-scheme-handler/http" = [ "helium.desktop" ];
      "x-scheme-handler/https" = [ "helium.desktop" ];
      "x-scheme-handler/about" = [ "helium.desktop" ];
      "x-scheme-handler/unknown" = [ "helium.desktop" ];
      "text/html" = [ "helium.desktop" ];
      "application/xhtml+xml" = [ "helium.desktop" ];
      "application/msword" = [ "writer.desktop" ];
      "application/vnd.openxmlformats-officedocument.wordprocessingml.document" = [ "writer.desktop" ];
      "application/vnd.oasis.opendocument.text" = [ "writer.desktop" ];
      "application/rtf" = [ "writer.desktop" ];
      "application/vnd.ms-excel" = [ "calc.desktop" ];
      "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet" = [ "calc.desktop" ];
      "application/vnd.oasis.opendocument.spreadsheet" = [ "calc.desktop" ];
      "text/csv" = [ "calc.desktop" ];
      "application/vnd.ms-powerpoint" = [ "impress.desktop" ];
      "application/vnd.openxmlformats-officedocument.presentationml.presentation" = [ "impress.desktop" ];
      "application/vnd.oasis.opendocument.presentation" = [ "impress.desktop" ];
      "image/avif" = [ "org.gnome.Loupe.desktop" ];
      "image/bmp" = [ "org.gnome.Loupe.desktop" ];
      "image/gif" = [ "org.gnome.Loupe.desktop" ];
      "image/heic" = [ "org.gnome.Loupe.desktop" ];
      "image/heif" = [ "org.gnome.Loupe.desktop" ];
      "image/jpeg" = [ "org.gnome.Loupe.desktop" ];
      "image/png" = [ "org.gnome.Loupe.desktop" ];
      "image/svg+xml" = [ "org.gnome.Loupe.desktop" ];
      "image/tiff" = [ "org.gnome.Loupe.desktop" ];
      "image/webp" = [ "org.gnome.Loupe.desktop" ];
    };
  };
  home.packages = with pkgs; [

    loupe
    lxqt.lxqt-policykit
    thunar-volman
    tumbler
  ];

  # LazyVim manages its own plugins; Nix only provides Neovim and the external
  # tools it shells out to (Treesitter compilation, pickers, lazygit).
  programs.neovim = {
    enable = true;
    viAlias = true;
    vimAlias = true;
    withRuby = false;
    withPython3 = false;
    # HM 26.11 writes provider settings to nvim/init.lua, which clashes with
    # the out-of-store nvim link below; pass them through the wrapper instead.
    sideloadInitLua = true;
    extraPackages = with pkgs; [
      curl
      fd
      gcc
      gnumake
      lazygit
      ripgrep
      tree-sitter
    ];
  };

  home.sessionVariables = {
    EDITOR = "nvim";
    VISUAL = "nvim";
    BROWSER = "helium";
    # Claude Code comes from the flake; a self-installed copy in
    # ~/.local/share/claude would share the login and race its refresh.
    DISABLE_AUTOUPDATER = "1";
    # Secrets are encrypted to the age key ssh-to-age derives from this SSH
    # key, the same one sops-nix imports (modules/secrets.nix).
    SOPS_AGE_KEY_CMD = "ssh-to-age -private-key -i $HOME/.ssh/id_ed25519_personal";
  };

  home.sessionPath = [ "$HOME/.local/bin" ];

  # Apps that draw their own cursor read XCURSOR_THEME/SIZE; keep them in step
  # with Umbriel's [input.cursor] so the pointer looks the same everywhere.
  home.pointerCursor = {
    enable = true;
    name = "Adwaita";
    package = pkgs.adwaita-icon-theme;
    size = 24;
  };

  programs.bash = {
    enable = true;
    # The desktop session exports __HM_SESS_VARS_SOURCED without home.sessionPath,
    # so hm-session-vars.sh skips the PATH prepend in terminals spawned from it.
    bashrcExtra = ''
      # herdr-core puts /run/current-system/sw/bin first in its terminals' PATH,
      # which shadows ~/.local/bin wrappers (gh) and the setuid sudo.
      case "$PATH" in
        /run/wrappers/bin:"$HOME/.local/bin":*) ;;
        *) export PATH="/run/wrappers/bin:$HOME/.local/bin:$PATH" ;;
      esac
    '';
    shellAliases = {
      "sys-switch" = ''"$HOME/system-configuration/scripts/switch"'';
      "ticket-worktree" = ''"$HOME/system-configuration/scripts/ticket-worktree"'';
      tunnel-up = "systemctl --user start cloudflared-quick-tunnel";
      tunnel-down = "systemctl --user stop cloudflared-quick-tunnel";
      tunnel-status = "systemctl --user status cloudflared-quick-tunnel --no-pager";
      tunnel-url = "journalctl --user -u cloudflared-quick-tunnel --no-pager -n 100 | grep -oE 'https://[-a-z0-9]+\\.trycloudflare\\.com' | tail -n 1";
      vpn-otp = ''oathtool --base32 --totp "$(cat /run/secrets/ritase/totp)" | tee /dev/tty | wl-copy'';
      vpn-up = ''sudo "$HOME/.local/bin/ritase-vpn" up'';
      vpn-up-full = ''sudo "$HOME/.local/bin/ritase-vpn" up-full'';
      vpn-down = ''sudo "$HOME/.local/bin/ritase-vpn" down'';
      vpn-status = ''"$HOME/.local/bin/ritase-vpn" status'';
      vpn-up-nm = ''nmcli --ask connection up id "ritase-royan-vpn"'';
      vpn-down-nm = ''nmcli connection down id "ritase-royan-vpn"'';
    };
  };

  programs.starship = {
    enable = true;
    settings = builtins.fromTOML (builtins.readFile ../dotfiles/starship.toml);
  };
  home.file = {
    ".local/bin/ghproxy" = {
      source = ../scripts/ghproxy;
      executable = true;
    };
    ".local/bin/ritase-vpn" = {
      source = ../dotfiles/noctalia/scripts/ritase-vpn;
      executable = true;
    };
    ".local/bin/dbeaver" = {
      text = ''
        #!/usr/bin/env bash
        exec env NO_AT_BRIDGE=1 GTK_THEME=Adwaita:light ${pkgs.dbeaver-bin}/bin/dbeaver "$@"
      '';
      executable = true;
    };
    ".local/bin/claude-usage" = {
      executable = true;
      text =
        let
          system = pkgs.stdenv.hostPlatform.system;
          claudeAgentAcp = inputs.llm-agents.packages.${system}.claude-agent-acp;
          claudeCode = inputs.claude-code.packages.${system}.default;
        in
        ''
          #!/usr/bin/env bash
          # Never refresh the login from the bar: refresh tokens are single
          # use, and racing the interactive claude after boot revokes it.
          # Wait for a real session to refresh, then report again.
          expires=$(${pkgs.jq}/bin/jq -r '.claudeAiOauth.expiresAt // 0' \
            "$HOME/.claude/.credentials.json" 2>/dev/null || echo 0)
          if [ "$expires" -le $(( $(date +%s) * 1000 + 60000 )) ]; then
            echo "claude-usage: access token expired; waiting for claude to refresh it" >&2
            exit 3
          fi
          exec ${pkgs.nodejs}/bin/node ${../dotfiles/noctalia/scripts/claude-usage.mjs} \
            ${claudeAgentAcp}/lib/node_modules/@agentclientprotocol/claude-agent-acp/node_modules/@anthropic-ai/claude-agent-sdk/sdk.mjs \
            ${claudeCode}/bin/claude
        '';
    };
    # Claude Code running on DeepSeek's Anthropic-compatible API, used as a
    # worker agent in Herdr panes. Its own config dir keeps it away from the
    # Anthropic login, sessions and memory in ~/.claude.
    ".local/bin/claude-deepseek" = {
      executable = true;
      text =
        let
          claudeCode = inputs.claude-code.packages.${pkgs.stdenv.hostPlatform.system}.default;
        in
        ''
          #!/usr/bin/env bash
          set -euo pipefail
          key_file=/run/secrets/deepseek/api-key
          if [ ! -r "$key_file" ]; then
            echo "claude-deepseek: $key_file missing; add deepseek/api-key to secrets/secrets.yaml" >&2
            exit 1
          fi
          model="''${DEEPSEEK_MODEL:-deepseek-flash[1m]}"
          export CLAUDE_CONFIG_DIR="$HOME/.claude-deepseek"
          export ANTHROPIC_BASE_URL=https://api.deepseek.com/anthropic
          export ANTHROPIC_AUTH_TOKEN="$(cat "$key_file")"
          export ANTHROPIC_MODEL="$model"
          export ANTHROPIC_DEFAULT_OPUS_MODEL="$model"
          export ANTHROPIC_DEFAULT_SONNET_MODEL="$model"
          export ANTHROPIC_DEFAULT_HAIKU_MODEL=deepseek-flash
          export CLAUDE_CODE_SUBAGENT_MODEL=deepseek-flash
          export CLAUDE_CODE_AUTO_COMPACT_WINDOW=786432
          export CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC=1
          unset ANTHROPIC_API_KEY
          exec ${claudeCode}/bin/claude "$@"
        '';
    };
    ".dotfiles/agents".source = "${widnyanaDotfiles}/agents";
    # gh with the work account under ~/codes/work, the active one elsewhere.
    # A wrapper rather than direnv, so agents and editors get it too.
    ".local/bin/gh" = {
      executable = true;
      text = ''
        #!/usr/bin/env bash
        case "$PWD/" in
          "$HOME/codes/work/"*)
            if [ -z "''${GH_TOKEN:-}" ]; then
              GH_TOKEN=$(${pkgs.gh}/bin/gh auth token -u firstaroyand 2>/dev/null) && export GH_TOKEN
            fi
            ;;
        esac
        exec ${pkgs.gh}/bin/gh "$@"
      '';
    };
    # Claude in Chrome for Helium. Claude Code only registers its native
    # messaging host for the browsers it knows (Chrome, Chromium, Brave, ...),
    # so Helium gets the same manifest by hand.
    ".config/net.imput.helium/NativeMessagingHosts/com.anthropic.claude_code_browser_extension.json".text =
      let
        claudeCode = inputs.claude-code.packages.${pkgs.stdenv.hostPlatform.system}.default;
        host = pkgs.writeShellScript "claude-chrome-native-host" ''
          exec ${claudeCode}/bin/claude --chrome-native-host
        '';
      in
      builtins.toJSON {
        name = "com.anthropic.claude_code_browser_extension";
        description = "Claude Code Browser Extension Native Host";
        path = "${host}";
        type = "stdio";
        allowed_origins = [ "chrome-extension://fcoeoabgfenejglbffodgkkbkcdhcgfn/" ];
      };
    # PR-Agent (docs.pr-agent.ai) from its Docker image, reviewing on DeepSeek.
    # The GitHub account follows the PR URL: dev-ritase uses the work account,
    # anything else goes through the gh wrapper above. Keys go in by name,
    # never on the command line.
    ".local/bin/pr-agent" = {
      executable = true;
      text = ''
        #!/usr/bin/env bash
        set -euo pipefail
        key_file=/run/secrets/deepseek/api-key
        if [ ! -r "$key_file" ]; then
          echo "pr-agent: $key_file missing; add deepseek/api-key to secrets/secrets.yaml" >&2
          exit 1
        fi
        # pr-agent only takes --pr_url/--issue_url; accept the dashed spelling.
        args=()
        work=
        for a in "$@"; do
          case "$a" in
            --pr-url*) a="--pr_url''${a#--pr-url}" ;;
            --issue-url*) a="--issue_url''${a#--issue-url}" ;;
          esac
          case "$a" in *github.com/dev-ritase/*) work=1 ;; esac
          args+=("$a")
        done
        if [ -z "''${GH_TOKEN:-}" ]; then
          if [ -n "$work" ]; then
            GH_TOKEN=$(${pkgs.gh}/bin/gh auth token -u firstaroyand)
          else
            GH_TOKEN=$("$HOME/.local/bin/gh" auth token)
          fi
        fi
        model="deepseek/''${PR_AGENT_MODEL:-deepseek-flash}"
        DEEPSEEK__KEY="$(cat "$key_file")"
        GITHUB__USER_TOKEN="$GH_TOKEN"
        export DEEPSEEK__KEY GITHUB__USER_TOKEN
        exec docker run --rm -it \
          -e DEEPSEEK__KEY -e GITHUB__USER_TOKEN \
          -e CONFIG__GIT_PROVIDER=github \
          -e CONFIG__MODEL="$model" \
          -e CONFIG__FALLBACK_MODELS="[\"$model\"]" \
          -e CONFIG__CUSTOM_MODEL_MAX_TOKENS=128000 \
          pragent/pr-agent@sha256:8978ae8f025883159ccc6f5bec51e6553347c77d14dbc5ca4bf3bb4a8726eb43 "''${args[@]}"
      '';
    };
    ".local/share/applications/dbeaver.desktop" = {
      text = ''
        [Desktop Entry]
        Version=1.0
        Type=Application
        Terminal=false
        Name=dbeaver-ce
        GenericName=Universal Database Manager
        Comment=Universal Database Manager and SQL Client.
        Exec=/home/${username}/.local/bin/dbeaver %U
        Icon=dbeaver
        Categories=IDE;Development
        StartupWMClass=DBeaver
        StartupNotify=true
        Keywords=Database;SQL;IDE;JDBC;ODBC;MySQL;PostgreSQL;Oracle;DB2;MariaDB
        MimeType=application/sql
      '';
    };
  };
  programs.ssh = {
    enable = true;
    enableDefaultConfig = false;
    # Host addresses stay out of this public repo; they are set there per host.
    includes = [ "~/.config/private/ssh-hosts" ];
    settings = {
      "*" = {
        ForwardAgent = false;
        ServerAliveInterval = 0;
        ServerAliveCountMax = 3;
        Compression = false;
        AddKeysToAgent = "no";
        HashKnownHosts = false;
        UserKnownHostsFile = "~/.ssh/known_hosts";
        ControlMaster = "no";
        ControlPath = "~/.ssh/master-%r@%n:%p";
        ControlPersist = "no";
      };

      github-personal = {
        HostName = "github.com";
        User = "git";
        IdentityFile = [ "~/.ssh/id_ed25519_personal" ];
        IdentitiesOnly = true;
      };

      github-work = {
        HostName = "github.com";
        User = "git";
        IdentityFile = [ "~/.ssh/id_ed25519_work" ];
        IdentitiesOnly = true;
      };

      lambda-dev = {
        User = "lambda";
        IdentityFile = [ "~/.ssh/lambda-staging" ];
        IdentitiesOnly = true;
      };

      lambda-staging = {
        User = "lambda";
        IdentityFile = [ "~/.ssh/lambda-staging" ];
        IdentitiesOnly = true;
      };

      lambda-prod = {
        User = "lambda";
        IdentityFile = [ "~/.ssh/lambda-prod" ];
        IdentitiesOnly = true;
      };

      gaikiken = {
        # Its MagicDNS name on our Headscale tailnet: reachable from any network
        # once gaikiken joins.
        HostName = "gaikiken.tailnet.internal";
        User = "yoran";
        IdentityFile = [ "~/.ssh/id_ed25519_gaikiken" ];
        IdentitiesOnly = true;
      };

      # The Jakarta VPS (hosts/denriken): public IPv4, keys only.
      denriken = {
        User = "yoran";
        IdentityFile = [ "~/.ssh/id_ed25519_denriken" ];
        IdentitiesOnly = true;
      };
    };
  };

  xdg.configFile = {
    "ghostty/config".source = ../dotfiles/ghostty/config;
    # Linked to the checkout, not the store: lazy.nvim writes lazy-lock.json
    # and lazyvim.json back into this directory.
    "nvim".source = config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}/system-configuration/dotfiles/nvim";
    "niri/config.kdl".source = ../dotfiles/niri/config.kdl;
    # Linked to the checkout so edits apply on save without a rebuild
    # (Umbriel watches its config file).
    "umbriel/config.toml".source = config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}/system-configuration/dotfiles/umbriel/config.toml";
    "noctalia/config.toml".source = ../dotfiles/noctalia/config.toml;
    "noctalia/nix-snowflake-colours.svg".source = ../dotfiles/noctalia/nix-snowflake-colours.svg;
    "noctalia/nix-snowflake-white.svg".source = ../dotfiles/noctalia/nix-snowflake-white.svg;
    # Path plugin source in config.toml; linked to the checkout so .luau edits
    # hot-reload without a rebuild.
    "noctalia/plugins".source = config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}/system-configuration/dotfiles/noctalia/plugins";
    "noctalia/scripts/sync-system-theme.sh" = {
      text = builtins.replaceStrings [ "@glib@" "@gsettings-desktop-schemas@" ] [ "${lib.getBin pkgs.glib}" "${pkgs.gsettings-desktop-schemas}" ] (builtins.readFile ../dotfiles/noctalia/scripts/sync-system-theme.sh);
      executable = true;
    };

    "zed/settings.template.json".source = ../dotfiles/zed/settings.json;
  };

  systemd.user.services.cloudflared-quick-tunnel = {
    Unit = {
      Description = "Manual Cloudflare Quick Tunnel for localhost:3001";
    };
    Service = {
      Type = "simple";
      ExecStart = "${pkgs.cloudflared}/bin/cloudflared tunnel --no-autoupdate --url http://127.0.0.1:3001";
      Restart = "on-failure";
      RestartSec = 5;
    };
  };

  systemd.user.services.noctalia = {
    Unit = {
      Description = "Noctalia shell";
      PartOf = [ "graphical-session.target" ];
      After = [ "graphical-session.target" ];
    };
    Service = {
      Type = "simple";
      ExecStartPre = "${pkgs.bash}/bin/bash -lc 'rm -f \"$XDG_RUNTIME_DIR\"/noctalia-*.lock'";
      ExecStart = "${inputs.noctalia.packages.${pkgs.stdenv.hostPlatform.system}.default}/bin/noctalia";
      Restart = "always";
      RestartSec = 2;
    };
    Install.WantedBy = [ "graphical-session.target" ];
  };

  # Reuse Noctalia's existing Wayland lock screen for logind lock and sleep
  # events. systemd-lock-handler bridges these targets from the active session.
  systemd.user.services.noctalia-lock = {
    Unit = {
      Description = "Lock the graphical session through Noctalia";
      Before = [ "lock.target" "sleep.target" ];
    };
    Service = {
      Type = "oneshot";
      ExecStart = "${inputs.noctalia.packages.${pkgs.stdenv.hostPlatform.system}.default}/bin/noctalia msg session lock";
    };
    Install.WantedBy = [ "lock.target" "sleep.target" ];
  };

  # Discord Rich Presence for herdr-core: "Herding N agents", counts only.
  # The app ("Herdr Core") and its `logo` art asset live in the Discord
  # Developer Portal; the ID is public, not a secret.
  systemd.user.services.herdr-presence = {
    Unit = {
      Description = "Discord Rich Presence for herdr-core";
      PartOf = [ "graphical-session.target" ];
      After = [ "graphical-session.target" ];
    };
    Service = {
      Type = "simple";
      ExecStart = "${pkgs.python3}/bin/python3 ${../scripts/herdr-presence}";
      Environment = [
        "HERDR_DISCORD_APP_ID=1585518257689858101"
        "PATH=/run/current-system/sw/bin"
      ];
      Restart = "on-failure";
      RestartSec = 30;
    };
    Install.WantedBy = [ "graphical-session.target" ];
  };

  systemd.user.services.lxqt-policykit-agent = {
    Unit = {
      Description = "PolicyKit authentication agent";
      PartOf = [ "graphical-session.target" ];
      After = [ "graphical-session.target" ];
    };
    Service = {
      Type = "simple";
      ExecStart = "${pkgs.lxqt.lxqt-policykit}/bin/lxqt-policykit-agent";
      Restart = "on-failure";
    };
    Install.WantedBy = [ "graphical-session.target" ];
  };


  home.activation.zedThemeSettings = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    if [ -L "$HOME/.config/zed/settings.json" ] || [ ! -e "$HOME/.config/zed/settings.json" ]; then
      $DRY_RUN_CMD rm -f "$HOME/.config/zed/settings.json"
      $DRY_RUN_CMD cp "$HOME/.config/zed/settings.template.json" "$HOME/.config/zed/settings.json"
    fi

    if [ -z "$DRY_RUN_CMD" ]; then
      ${pkgs.python3}/bin/python3 - <<'PY'
import json
import os
import re
import tempfile
from pathlib import Path

COMMENT_RE = re.compile(r'("(?:\\.|[^"\\])*")|//[^\n]*|/\*[\s\S]*?\*/')
TRAILING_COMMA_RE = re.compile(r'("(?:\\.|[^"\\])*")|,(\s*[}\]])')

path = Path.home() / ".config/zed/settings.json"
text = path.read_text()
# Zed settings use JSONC (line/block comments and trailing commas). Strip both
# outside string literals and rewrite strict JSON preserving all keys.
no_comments = COMMENT_RE.sub(
    lambda m: m.group(1) if m.group(1) is not None else "",
    text,
)
json_text = TRAILING_COMMA_RE.sub(
    lambda m: m.group(1) if m.group(1) is not None else m.group(2),
    no_comments,
)
settings = json.loads(json_text)

settings.setdefault("theme", {}).update({
    "mode": "system",
    "light": "Gruvbox Light Soft",
    "dark": "Gruvbox Dark Soft",
})
settings.setdefault("icon_theme", {}).update({
    "mode": "system",
    "light": "Zed (Default)",
    "dark": "Zed (Default)",
})

with tempfile.NamedTemporaryFile(
    mode="w", dir=path.parent, prefix="settings.json.", delete=False
) as temporary:
    json.dump(settings, temporary, indent=2)
    temporary.write("\n")
    temporary_path = temporary.name

os.replace(temporary_path, path)
PY
    fi
  '';

}
