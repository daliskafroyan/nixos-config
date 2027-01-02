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

  # widnyana's agent prompts (meta7 coordinator, design-graph notes). Fetched
  # rather than copied: the repo has no license. meta7.prompt hardcodes
  # ~/.dotfiles/agents, so it is linked there.
  widnyanaDotfiles = pkgs.fetchFromGitHub {
    owner = "widnyana";
    repo = "dotfiles";
    rev = "c684256a974a4faf08eca30b350318b3cc45f46a";
    hash = "sha256-gUmnhj5qufD3pWgdz10KwrTFFwzsdLxi8I23FINDxBA=";
  };

  # claude-meta7 PROMPT [claude args...]: run Claude Code with meta7 as the
  # system prompt, feeding PROMPT (a .context/.impl file, or - for stdin).
  # CLAUDE_META7_CLAUDE picks the launcher, CLAUDE_META7_MODEL the model.
  claudeMeta7 = ''
    #!/usr/bin/env bash
    set -euo pipefail
    if [ $# -eq 0 ] || [ "$1" = -h ] || [ "$1" = --help ]; then
      echo "usage: ''${0##*/} PROMPT [claude args...]  (PROMPT: file, or - for stdin)" >&2
      [ $# -gt 0 ] && exit 0 || exit 2
    fi
    prompt=$1
    shift
    args=(
      --allowedTools "Bash,Read,Write,Edit,Glob,Grep,Agent,TaskCreate,TaskUpdate,TaskGet,TaskList,WebFetch,WebSearch"
      --system-prompt-file "$HOME/.dotfiles/agents/meta7.prompt"
    )
    [ -n "''${CLAUDE_META7_MODEL:-}" ] && args+=(--model "$CLAUDE_META7_MODEL")
    launcher=''${CLAUDE_META7_CLAUDE:-claude}
    if [ "$prompt" = - ]; then
      exec "$launcher" "''${args[@]}" "$@"
    fi
    [ -f "$prompt" ] || { echo "''${0##*/}: prompt file not found: $prompt" >&2; exit 1; }
    exec "$launcher" "''${args[@]}" "$@" < "$prompt"
  '';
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
      "x-scheme-handler/paper" = [ "paper-desktop.desktop" ];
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

    gitui
    loupe
    lxqt.lxqt-policykit
    xfce.thunar-volman
    xfce.tumbler
  ];

  # LazyVim manages its own plugins; Nix only provides Neovim and the external
  # tools it shells out to (Treesitter compilation, pickers, lazygit).
  programs.neovim = {
    enable = true;
    viAlias = true;
    vimAlias = true;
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
    # Secrets are encrypted to the age key ssh-to-age derives from this SSH
    # key, the same one sops-nix imports (modules/secrets.nix).
    SOPS_AGE_KEY_CMD = "ssh-to-age -private-key -i $HOME/.ssh/id_ed25519_personal";
  };

  home.sessionPath = [ "$HOME/.local/bin" ];

  # Apps that draw their own cursor read XCURSOR_THEME/SIZE; keep them in step
  # with Umbriel's [input.cursor] so the pointer looks the same everywhere.
  home.pointerCursor = {
    name = "Adwaita";
    package = pkgs.adwaita-icon-theme;
    size = 24;
  };

  programs.helix = {
    enable = true;
    settings = {
      theme = "gruvbox";
      editor = {
        mouse = true;
        cursorline = true;
        bufferline = "multiple";
        color-modes = true;
        true-color = true;

        cursor-shape = {
          normal = "block";
          insert = "bar";
          select = "underline";
        };

        indent-guides = {
          render = true;
        };

        soft-wrap = {
          enable = true;
        };
      };
    };
    extraPackages = with pkgs; [
      nil
    ];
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
      vpn-up = ''sudo "$HOME/.local/bin/ritase-vpn" up'';
      vpn-up-full = ''sudo "$HOME/.local/bin/ritase-vpn" up-full'';
      vpn-down = ''sudo "$HOME/.local/bin/ritase-vpn" down'';
      vpn-status = ''"$HOME/.local/bin/ritase-vpn" status'';
      vpn-up-nm = ''nmcli --ask connection up id "ritase-royan-vpn"'';
      vpn-down-nm = ''nmcli connection down id "ritase-royan-vpn"'';
      vpn-scolarsia-up = ''sudo "$HOME/.local/bin/scolarsia-vpn" up'';
      vpn-scolarsia-down = ''sudo "$HOME/.local/bin/scolarsia-vpn" down'';
      vpn-scolarsia-status = ''"$HOME/.local/bin/scolarsia-vpn" status'';
    };
  };

  programs.starship = {
    enable = true;
    settings = builtins.fromTOML (builtins.readFile ../dotfiles/starship.toml);
  };
  home.file = {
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
    # meta7's BENDTT: Bend 2's support dir (bendtt.lean, base.bend, effs).
    ".bend/bend2".source = "${inputs.bend.packages.${pkgs.stdenv.hostPlatform.system}.default}/libexec/bend/bend2";
    ".local/bin/claude-meta7" = {
      executable = true;
      text = claudeMeta7;
    };
    # Same, with every meta7 agent wave running on DeepSeek.
    ".local/bin/claude-meta7-ds" = {
      executable = true;
      text = ''
        #!/usr/bin/env bash
        exec env CLAUDE_META7_CLAUDE=claude-deepseek "$HOME/.local/bin/claude-meta7" "$@"
      '';
    };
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
    ".local/bin/scolarsia-vpn" = {
      source = ../dotfiles/noctalia/scripts/scolarsia-vpn;
      executable = true;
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
    matchBlocks = {
      "*" = {
        forwardAgent = false;
        serverAliveInterval = 0;
        serverAliveCountMax = 3;
        compression = false;
        addKeysToAgent = "no";
        hashKnownHosts = false;
        userKnownHostsFile = "~/.ssh/known_hosts";
        controlMaster = "no";
        controlPath = "~/.ssh/master-%r@%n:%p";
        controlPersist = "no";
      };

      github-personal = {
        hostname = "github.com";
        user = "git";
        identityFile = [ "~/.ssh/id_ed25519_personal" ];
        identitiesOnly = true;
      };

      github-work = {
        hostname = "github.com";
        user = "git";
        identityFile = [ "~/.ssh/id_ed25519_work" ];
        identitiesOnly = true;
      };

      lambda-dev = {
        user = "lambda";
        identityFile = [ "~/.ssh/lambda-staging" ];
        identitiesOnly = true;
      };

      lambda-staging = {
        user = "lambda";
        identityFile = [ "~/.ssh/lambda-staging" ];
        identitiesOnly = true;
      };

      lambda-prod = {
        user = "lambda";
        identityFile = [ "~/.ssh/lambda-prod" ];
        identitiesOnly = true;
      };

      gaikiken = {
        # Tailscale stays reachable when the server moves to another network.
        hostname = "gaikiken.tailnet.internal";
        user = "yoran";
        identityFile = [ "~/.ssh/id_ed25519_gaikiken" ];
        identitiesOnly = true;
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
