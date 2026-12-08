# AeroThemePlasma (Windows 7 look for Plasma): https://github.com/nyakase/aerothemeplasma-nix
# The module comes from the `aerothemeplasma-nix` flake input (imported in flake.nix).
# Its packages are built from the input's own pkgs, so the plasma-xdg-data-dirs shim
# does not apply to the aerothemeplasma session.
#
# Uninstall: drop this module + flake input, switch Global Theme back to Breeze and
# fonts to Noto Sans, and delete ~/.config/aerothemeplasmarc.
{ ... }:

{
  services.displayManager = {
    sddm = {
      enable = true;
      wayland.enable = true;
    };
    defaultSession = "aerothemeplasma";
  };

  programs.aeroshell = {
    enable = true;
    fonts.segoe.enable = true;
    polkit.enable = true; # UAC-style polkit agent
    aerothemeplasma = {
      enable = true;
      sddm.enable = true;
      # plymouth.enable: skipped, LUKS prompt + trimmed kernel initrd
    };
  };

  programs.linver.enable = true;
  programs.execbin.enable = true;
}
