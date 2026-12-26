{ inputs, hostName, username, pkgsUnstable, ... }:

let
  userHomeModule = ../../home + "/${username}.nix";
in
{
  imports = [
    inputs.sops-nix.nixosModules.sops
    inputs.home-manager.nixosModules.home-manager
    ../../modules/system.nix
    ../../modules/fonts.nix
    ../../modules/packages.nix
    ../../modules/secrets.nix
  ];

  networking.hostName = hostName;

  home-manager = {
    useGlobalPkgs = true;
    useUserPackages = true;
    backupFileExtension = "backup";
    extraSpecialArgs = { inherit inputs hostName username pkgsUnstable; };
    users.${username} = import userHomeModule;
  };

  system.stateVersion = "25.11";
}
