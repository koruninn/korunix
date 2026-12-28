{pkgs, ...}: {
  virtualisation.waydroid = {
    enable = true;
    # Kernels recientes ya no incluyen ip_tables; usar el backend nftables.
    package = pkgs.waydroid-nftables;
  };
}
