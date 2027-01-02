# denriken (電離圏, ionosphere): the VPS in Jakarta that relays between the
# other machines. 2 vCPU, 2 GB RAM, 40 GB disk, KVM, BIOS boot, public IPv4
# mapped onto the DHCP address on eth0.
#
# A server, not the laptop: it does not import ../common (desktop, fonts,
# home-manager user). Installed with nixos-anywhere; updated from the laptop:
#   nixos-rebuild switch --flake .#denriken --target-host denriken --use-remote-sudo
{
  modulesPath,
  inputs,
  hostName,
  username,
  ...
}:
let
  keys = [
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIFB/IDdeBHl3YbP2Rl6qcskur41Rodxm50jSYcAKbE+I yoran@nixos -> denriken"
  ];
in
{
  imports = [
    (modulesPath + "/profiles/qemu-guest.nix")
    inputs.disko.nixosModules.disko
    ./disk-config.nix
    ./headscale.nix
    ./vaultwarden.nix
    ./gatus.nix
    ./backup.nix
  ];

  networking.hostName = hostName;
  time.timeZone = "Asia/Jakarta";

  boot.loader.grub.enable = true; # disko points GRUB at the EF02 partition

  services.qemuGuest.enable = true;
  zramSwap.enable = true; # 2 GB RAM: room for nix builds

  # Keys only, non-root only (yoran escalates via wheel sudo). The firewall
  # opens 22 for sshd and fail2ban throttles brute-force scanners.
  services.openssh = {
    enable = true;
    settings = {
      PasswordAuthentication = false;
      KbdInteractiveAuthentication = false;
      PermitRootLogin = "no";
    };
  };
  services.fail2ban = {
    enable = true;
    maxretry = 5;
    bantime = "1h";
    bantime-increment = {
      enable = true;
      maxtime = "48h";
    };
  };
  networking.firewall.enable = true;

  users.users.${username} = {
    isNormalUser = true;
    extraGroups = [ "wheel" ];
    openssh.authorizedKeys.keys = keys;
  };
  # No password exists for the user, so sudo cannot ask for one.
  security.sudo.wheelNeedsPassword = false;

  # Bound journal disk usage on the 40 GB VPS.
  services.journald.settings.Journal.SystemMaxUse = "250M";

  nix = {
    settings = {
      auto-optimise-store = true;
      experimental-features = [
        "nix-command"
        "flakes"
      ];
      # Lets the laptop push builds here for `nixos-rebuild --target-host`.
      trusted-users = [ username ];
    };
    gc = {
      automatic = true;
      dates = "weekly";
      options = "--delete-older-than 14d";
    };
  };

  system.stateVersion = "25.11";
}
