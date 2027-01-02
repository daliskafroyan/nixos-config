{ inputs, pkgs, pkgsUnstable, ... }:

let
  # Statically linked, so the release binary runs as-is. Its self-update
  # (`hc update`) cannot replace a store path: bump version and hash here.
  herdrCore = pkgs.stdenvNoCC.mkDerivation rec {
    pname = "herdr-core";
    version = "0.1.14";

    src = pkgs.fetchurl {
      url = "https://releases.herdr.dev/core/${version}/herdr-core-linux-x86_64.tar.gz";
      hash = "sha256-6dur3q0M4M495RtvVMyVSe/tu0Gy+ESLaTKrDRRCND4=";
    };

    dontConfigure = true;
    dontBuild = true;

    sourceRoot = ".";

    installPhase = ''
      runHook preInstall
      install -Dm0755 herdr-core "$out/bin/herdr-core"
      ln -s herdr-core "$out/bin/hc"
      runHook postInstall
    '';

    meta = with pkgs.lib; {
      description = "Run programs and coding agents in terminals that stay alive";
      homepage = "https://herdr.dev";
      mainProgram = "hc";
      platforms = [ "x86_64-linux" ];
    };
  };

  # GPUI desktop client for herdr-core. It links xcb/xkbcommon and dlopens
  # Vulkan, EGL and Wayland, so those go on its runpath. Update like herdrCore.
  herdrApp = pkgs.stdenv.mkDerivation rec {
    pname = "herdr-app";
    version = "0.1.9";

    src = pkgs.fetchurl {
      url = "https://releases.herdr.dev/app/${version}/herdr-app-linux-x86_64.tar.gz";
      hash = "sha256-2m97QPbEFsW03vjbz4t2Z30Cvk9LRdBqTWWHZoUOC0U=";
    };

    nativeBuildInputs = [ pkgs.autoPatchelfHook pkgs.copyDesktopItems ];
    buildInputs = with pkgs; [ libxcb libxkbcommon stdenv.cc.cc.lib ];
    runtimeDependencies = with pkgs; [ libGL vulkan-loader wayland ];

    dontConfigure = true;
    dontBuild = true;

    desktopItems = [
      (pkgs.makeDesktopItem {
        name = "herdr-app";
        desktopName = "Herdr";
        comment = "Terminals and coding agents that keep running";
        exec = "herdr-app";
        icon = "herdr-app";
        categories = [ "Development" ];
        startupWMClass = "herdr-app";
      })
    ];

    installPhase = ''
      runHook preInstall
      install -Dm0755 herdr-app "$out/bin/herdr-app"
      install -Dm0644 herdr-app.svg "$out/share/icons/hicolor/scalable/apps/herdr-app.svg"
      runHook postInstall
    '';

    meta = with pkgs.lib; {
      description = "Desktop app for terminals and coding agents running in herdr-core";
      homepage = "https://herdr.dev";
      mainProgram = "herdr-app";
      platforms = [ "x86_64-linux" ];
    };
  };

  # Adaptive teaching app (Electron, AGPL-3.0). Its in-app updater cannot
  # replace a store path: bump version and hash here (hash is the release's
  # published SHA-256). The AppImage's launcher passes --no-sandbox; this host
  # allows user namespaces, so the launcher below keeps Electron's sandbox.
  learnharness =
    let
      pname = "learnharness";
      version = "0.8.0";
      src = pkgs.fetchurl {
        url = "https://github.com/amosblomqvist/learnharness/releases/download/v${version}/LearnHarness-${version}-x86_64.AppImage";
        hash = "sha256-r3ibkQGXV3fXKaoE120msGuNsU86vNiuoVhVfGFPoLo=";
      };
      contents = pkgs.appimageTools.extract { inherit pname version src; };
    in
    pkgs.appimageTools.wrapType2 {
      inherit pname version src;

      extraInstallCommands = ''
        install -Dm444 ${contents}/learnharness.desktop $out/share/applications/learnharness.desktop
        substituteInPlace $out/share/applications/learnharness.desktop \
          --replace-fail 'Exec=AppRun --no-sandbox %U' 'Exec=learnharness %U'
        cp -r ${contents}/usr/share/icons $out/share/
      '';

      meta = with pkgs.lib; {
        description = "Agent harness for learning: adaptive teaching, practice and a knowledge graph";
        homepage = "https://github.com/amosblomqvist/learnharness";
        license = licenses.agpl3Only;
        maintainers = [ ];
        platforms = [ "x86_64-linux" ];
        sourceProvenance = with sourceTypes; [ binaryNativeCode ];
        mainProgram = "learnharness";
      };
    };

  # GTK 3 rejects `border-spacing`; the Gruvbox theme includes it in its
  # dropdown styling, producing a warning every time a GTK 3 application starts.
  gruvboxGtkTheme = pkgs.gruvbox-gtk-theme.overrideAttrs (old: {
    postPatch = (old.postPatch or "") + ''
      find . -path '*/gtk-3.0/gtk.css' -type f \
        -exec sed -i '/^[[:space:]]*border-spacing: 6px;[[:space:]]*$/d' {} +
    '';
  });

  # Upstream's package with our nixpkgs. Release 0.68.0's desktop entry runs
  # `AppRun %U`, without the `--no-sandbox` its --replace-fail expects.
  openbot =
    let
      expr = builtins.replaceStrings [ "'Exec=AppRun --no-sandbox %U'" ] [ "'Exec=AppRun %U'" ]
        (builtins.readFile "${inputs.openbot}/nix/package.nix");
    in
    pkgs.callPackage (builtins.toFile "openbot.nix" expr) {
      sources = pkgs.lib.importJSON "${inputs.openbot}/nix/sources.json";
    };
in
{
  environment.systemPackages = with pkgs; [
    age
    ghostty
    authenticator
    oath-toolkit
    btop
    bubblewrap
    cloudflared
    gh
    git
    jq
    nvd
    playerctl
    rsync
    unzip
    zip
    networkmanagerapplet
    openvpn
    sops
    ssh-to-age
    thunar
    thunar-archive-plugin
    xarchiver
    gruvboxGtkTheme
    gruvbox-dark-icons-gtk
    adwaita-icon-theme
    wl-clipboard
    xwayland-satellite
    wdisplays
    gnome-disk-utility
    libreoffice
    inputs.helium-browser.packages.${pkgs.stdenv.hostPlatform.system}.helium
    tor-browser
    pear-desktop
    inputs.zed.packages.${pkgs.stdenv.hostPlatform.system}.default
    # From unstable for 2.10.0+ (2.9.0 in 26.11; 2.5.5 bundled an expired cert).
    pkgsUnstable.antigravity-ide
    (pkgs.callPackage ./rscode.nix { })
    obsidian
    discord
    dbeaver-bin
    mongosh
    fastfetch
    nodejs
    python3
    herdrCore
    herdrApp
    # Review tool used by the bercail Herdr layout (0.31.0 in unstable).
    pkgsUnstable.tuicr
    # Desktop app (t3code-desktop) and `t3` CLI.
    t3code
    inputs.claude-code.packages.${pkgs.stdenv.hostPlatform.system}.default
    inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}.aven
    inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}.claude-agent-acp
    inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}.herdr
    inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}.antigravity-cli
    learnharness
    pavucontrol
    inputs.noctalia.packages.${pkgs.stdenv.hostPlatform.system}.default
    # PolyForm Noncommercial: personal projects only, not work.
    openbot
  ];
}
