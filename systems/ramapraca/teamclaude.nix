# TeamClaude: multi-account proxy for Claude Code and Codex.
# https://github.com/KarpelesLab/teamclaude
#
# Runs the proxy (`teamclaude server --headless`) as a system service under the
# artur9010 account, using the same config file the interactive CLI uses
# (~/.config/teamclaude.json), so `teamclaude login` / `attach` / `status`
# / `run` talk to this instance. Binds to 127.0.0.1:3456 (loopback callers are
# exempt from the proxy API key; remote access is off unless explicitly enabled
# in the config).
#
# Usage:
#   teamclaude login    # add an account (OAuth, once per account)
#   teamclaude import   # or reuse the existing Claude Code login
#   eval "$(teamclaude env)"   # route `claude` through the proxy
#   teamclaude attach   # TUI dashboard against the running service
{
  pkgs,
  lib,
  ...
}:

let
  teamclaude = pkgs.callPackage ../../pkgs/teamclaude { };
  configDir = "/home/artur9010/.config";
in
{
  environment.systemPackages = [ teamclaude ];

  systemd.services.teamclaude = {
    description = "TeamClaude proxy for Claude Code";
    wantedBy = [ "multi-user.target" ];
    after = [ "network-online.target" ];
    wants = [ "network-online.target" ];

    environment = {
      # Same mutable config the CLI reads/writes; the proxy persists refreshed
      # OAuth tokens, account changes and quota state next to it.
      TEAMCLAUDE_CONFIG = "${configDir}/teamclaude.json";
      TEAMCLAUDE_DISABLE_AUTOUPDATE = "1";
    };

    serviceConfig = {
      Type = "simple";
      User = "artur9010";
      Group = "users";
      ExecStart = "${lib.getExe teamclaude} server --headless";
      WorkingDirectory = configDir;
      Restart = "on-failure";
      RestartSec = 5;

      # Hardening: the proxy only needs to write its own config directory
      # (config, state file, MITM certs) and read ~/.claude for optional
      # session titles; everything else stays read-only.
      NoNewPrivileges = true;
      PrivateTmp = true;
      PrivateDevices = true;
      ProtectSystem = "strict";
      ReadWritePaths = [ configDir ];
      ProtectKernelTunables = true;
      ProtectKernelModules = true;
      ProtectControlGroups = true;
      ProtectClock = true;
      ProtectHostname = true;
      RestrictNamespaces = true;
      RestrictRealtime = true;
      RestrictSUIDSGID = true;
      LockPersonality = true;
      # AF_NETLINK: glibc getaddrinfo uses it to check interface/IPv6 state.
      RestrictAddressFamilies = [
        "AF_UNIX"
        "AF_INET"
        "AF_INET6"
        "AF_NETLINK"
      ];
      UMask = "0077";
    };
  };
}
