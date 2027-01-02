{ pkgs, ... }:

{
  imports = [
    ../common
    ./hardware-configuration.nix
  ];

  # On 6.12 the amdgpu display idle worker (DCN 3.5, dc_dmub_srv_apply_idle_power_optimizations)
  # soft-locked a CPU for a whole s2idle suspend, so the laptop stayed awake
  # and hot in the bag. Newer kernels carry the DCN 3.5 idle fixes.
  boot.kernelPackages = pkgs.linuxPackages_latest;
}
