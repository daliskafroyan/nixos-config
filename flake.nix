{
  description = "Yoran's NixOS system and home configuration";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-25.11";
    nixpkgs-unstable.url = "github:NixOS/nixpkgs/nixos-unstable";
    home-manager = {
      url = "github:nix-community/home-manager/release-25.11";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    claude-code = {
      url = "github:sadjow/claude-code-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    sops-nix = {
      url = "github:Mic92/sops-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # Same as umbriel: the cachix branch tracks commits with binaries on
    # noctalia.cachix.org, so updates download instead of building.
    noctalia.url = "github:noctalia-dev/noctalia/cachix";
    # The cachix branch tracks commits whose binaries are on umbriel.cachix.org;
    # its nixpkgs must not follow ours or the cached store paths stop matching.
    umbriel.url = "github:noctalia-dev/umbriel/cachix";
    # Bend 2 (prebuilt release); meta7's formal-verification waves run `bend --verdict`.
    bend = {
      url = "github:bendlang/bend";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    helium-browser.url = "github:oxcl/nix-flake-helium-browser";
    zed.url = "github:zed-industries/zed";
    llm-agents.url = "github:numtide/llm-agents.nix";
    openspec = {
      url = "github:Fission-AI/OpenSpec";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = inputs@{ nixpkgs, ... }:
    let
      lib = nixpkgs.lib;
      system = "x86_64-linux";
      username = "yoran";
      # Single lazy unstable instance shared across hosts that need newer leaf
      # packages; hosts that never reference pkgsUnstable never evaluate it.
      pkgsUnstable = import inputs.nixpkgs-unstable {
        inherit system;
        config.allowUnfree = true;
      };
      hostEntries = builtins.readDir ./hosts;
      hostNames = builtins.filter (name: hostEntries.${name} == "directory" && name != "common") (builtins.attrNames hostEntries);
      mkHost = hostName: nixpkgs.lib.nixosSystem {
        specialArgs = { inherit inputs hostName username pkgsUnstable; };
        modules = [
          { nixpkgs.hostPlatform = system; }
          (./hosts + "/${hostName}")
        ];
      };
    in
    {
      nixosConfigurations = lib.genAttrs hostNames mkHost;
      formatter.${system} = nixpkgs.legacyPackages.${system}.nixfmt-rfc-style;
    };
}
