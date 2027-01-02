{ pkgs, inputs, username, ... }:

{
  imports = [ inputs.umbriel.nixosModules.default ];

  nixpkgs.config.allowUnfree = true;
  nix.settings = {
    auto-optimise-store = true;
    experimental-features = [ "nix-command" "flakes" ];
    extra-substituters = [
      "https://noctalia.cachix.org"
      "https://zed.cachix.org"
      "https://cache.numtide.com"
      "https://umbriel.cachix.org"
    ];
    extra-trusted-public-keys = [
      "noctalia.cachix.org-1:pCOR47nnMEo5thcxNDtzWpOxNFQsBRglJzxWPp3dkU4="
      "zed.cachix.org-1:/pHQ6dpMsAZk2DiP4WCL0p9YDNKWj2Q5FL20bNmw1cU="
      "niks3.numtide.com-1:DTx8wZduET09hRmMtKdQDxNNthLQETkc/yaX7M4qK0g="
      "umbriel.cachix.org-1:JfNq/2yg2S6D6z4Z2dVSZrZlDPQTKtexB6GAVLD98nw="
    ];
  };

  services.xserver.enable = true;
  # Noctalia's own compositor is the default session; niri stays installed as a
  # fallback session that GDM can still start.
  programs.umbriel.enable = true;
  programs.niri.enable = true;
  programs.steam.enable = true;
  programs.xwayland.enable = true;
  # Lets prebuilt binaries (e.g. LSP servers downloaded by Mason) find a dynamic linker.
  programs.nix-ld.enable = true;
  services.displayManager.gdm.enable = true;
  services.displayManager.defaultSession = "umbriel";
  xdg.portal.enable = true;
  security.polkit.enable = true;

  boot.loader.systemd-boot = {
    enable = true;
    # /boot is 256 MiB and linuxPackages_latest rotates kernels frequently;
    # cap boot entries so 30-day Nix GC never fills the ESP.
    configurationLimit = 8;
    # Prevent unauthenticated kernel cmdline edits (e.g. init=/bin/sh) at boot.
    editor = false;
  };
  boot.loader.efi.canTouchEfiVariables = true;

  networking.networkmanager.enable = true;
  networking.networkmanager.plugins = with pkgs; [
    networkmanager-openvpn
  ];
  # Tailscale's openresolv fallback keeps forwarding DNS to the previous
  # network's resolvers after a resume or network change; with resolved it
  # only takes *.ts.net and the rest follows the current network's DNS.
  # Disable LLMNR (5355) and mDNS (5353) listeners to prevent LAN name spoofing.
  services.resolved = {
    enable = true;
    settings.Resolve = {
      LLMNR = false;
      MulticastDNS = false;
    };
  };
  # Private access to gaikiken and its Jellyfin instance from any network.
  # The tailnet is our own: Headscale on denriken (hosts/denriken/headscale.nix),
  # not Tailscale's servers. tailscaled remembers the login server; joining
  # once was:
  #   sudo tailscale up --reset --force-reauth --login-server=https://hs.yoran.dev \
  #     --authkey="$(ssh denriken sudo headscale preauthkeys create --user 1 -e 10m)"
  # extraUpFlags only apply with authKeyFile, so they would not do this here.
  services.tailscale = {
    enable = true;
    extraSetFlags = [ "--accept-dns=true" ];
  };
  networking.firewall = {
    enable = true;
    interfaces.tailscale0 = {
      allowedTCPPorts = [ 22000 ];
      allowedUDPPorts = [ 22000 ];
    };
  };
  services.syncthing = {
    enable = true;
    user = username;
    dataDir = "/home/${username}/Documents";
    configDir = "/home/${username}/.config/syncthing";
    guiAddress = "127.0.0.1:8384";
    openDefaultPorts = false;
  };
  hardware.bluetooth = {
    enable = true;
    # Keep the adapter available for manual use without powering it on at boot.
    powerOnBoot = false;
  };
  zramSwap.enable = true;

  # Kill the largest eligible workload before the kernel OOM killer destabilizes
  # the graphical session. Do not run systemd-oomd alongside earlyoom.
  systemd.oomd.enable = false;
  services.earlyoom = {
    enable = true;
    freeMemThreshold = 8;
    freeSwapThreshold = 15;
    reportInterval = 300;
    extraArgs = [
      # Compositors reset OOMScoreAdjust after startup, so use earlyoom's own
      # supported candidate filter to preserve them.
      "--avoid"
      "^(niri|umbriel)$"
    ];
  };

  services.systemd-lock-handler.enable = true;
  services.logind.settings.Login = {
    HandleLidSwitch = "suspend";
    HandleLidSwitchDocked = "ignore";
  };

  nix.gc = {
    automatic = true;
    dates = "weekly";
    options = "--delete-older-than 30d";
    persistent = true;
    randomizedDelaySec = "45min";
  };
  nix.optimise = {
    automatic = true;
    dates = [ "weekly" ];
  };
  services.power-profiles-daemon.enable = true;
  services.upower.enable = true;
  services.udisks2.enable = true;
  # Gives Thunar the GVFS D-Bus/GIO backends needed for SFTP locations.
  services.gvfs.enable = true;

  time.timeZone = "Asia/Jakarta";
  i18n.defaultLocale = "en_US.UTF-8";

  services.xserver.xkb = {
    layout = "us";
    variant = "";
  };

  users.users.${username} = {
    isNormalUser = true;
    description = username;
    extraGroups = [ "networkmanager" "wheel" "docker" ];
    packages = with pkgs; [ ];
  };

  virtualisation.docker = {
    enable = true;
    package = pkgs.docker_29;
    daemon.settings = {
      # Docker DNAT rules bypass networking.firewall; bind `-p HOST:CONT` to
      # loopback by default unless 0.0.0.0: is requested explicitly.
      ip = "127.0.0.1";
      # Keep container bridges out of 172.16.0.0/12 so they never collide with
      # work VPN routes.
      default-address-pools = [
        {
          base = "192.168.240.0/20";
          size = 24;
        }
      ];
    };
  };

  environment.pathsToLink = [
    "/share/icons"
    "/share/themes"
  ];

  environment.sessionVariables = {
    NIXOS_OZONE_WL = "1";
  };
}
