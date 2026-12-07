# Shorter XDG_DATA_DIRS for the Plasma session: https://github.com/NixOS/nixpkgs/issues/126590
#
# The KDE setup hooks give every plasma-workspace binary one `--prefix XDG_DATA_DIRS` per
# dependency (~80 entries). Everything in the session descends from those binaries and
# inherits the list, so every lookup (menu entries, icons, services, ...) scans all of those
# paths, which makes kickoff, tray popups and app startup slow.
#
# Instead of recompiling plasma-workspace, this builds a shim of the cached package (seconds):
# the binary wrappers are regenerated with those prefixes replaced by one merged tree in an
# extra `xdgdata` output, the real binaries are copied (KWin trust), and units/services/desktop
# files are rewritten to point at the shim. See shim.sh. Idea from
# https://github.com/alsaghir/nix-config/commit/8e8ae62 and https://github.com/jackboykin/laminix
#
# `//`, not `overrideScope`: only plasma-workspace's own wrappers start the session, and
# overrideScope would also rebuild every package that depends on it.
#
# Check inside the session: `echo "$XDG_DATA_DIRS" | tr : '\n' | wc -l`.
# Remove once the issue is fixed upstream.
{ lib, ... }:
{
  nixpkgs.overlays = [
    (_final: prev: {
      kdePackages = prev.kdePackages // {
        plasma-workspace =
          let
            orig = prev.kdePackages.plasma-workspace;
            # `sessions` holds the login manager's plasma.desktop, which must start the shim.
            otherOutputs = lib.subtractLists [ "out" "sessions" ] orig.outputs;
          in
          prev.runCommand orig.name {
            outputs = [
              "out"
              "sessions"
              "xdgdata"
            ];
            orig = orig.out;
            origSessions = orig.sessions;
            inherit (prev.makeBinaryWrapper) extractCmd;
            nativeBuildInputs = [
              prev.makeBinaryWrapper
              prev.lndir
              prev.shared-mime-info
            ];
            # Other outputs (dev, sessions, ...) come straight from the original.
            passthru =
              (orig.passthru or { })
              // {
                inherit (orig) pname version;
                unshimmed = orig;
              }
              // lib.genAttrs otherOutputs (o: orig.${o});
            meta = orig.meta // {
              outputsToInstall = [ "out" ];
            };
          } "source ${./shim.sh}";
      };
    })
  ];
}
