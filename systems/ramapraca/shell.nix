{
  lib,
  pkgs,
  ...
}:

{
  programs.zsh = {
    enable = true;
    syntaxHighlighting = {
      enable = true;
    };
    autosuggestions = {
      enable = true;
    };
    shellAliases = {
      ncdu = "dua i";
    };
    ohMyZsh = {
      enable = true;
      plugins = [
        "docker"
        "git"
        "kubectl"
        "helm"
      ];
      theme = "jispwoso";
    };
  };
  users.defaultUserShell = lib.getExe pkgs.zsh;

  environment.systemPackages = with pkgs; [
    wget
    btop-rocm
    git
    dua # a biiiiit faster ncdu
    rclone
    rsync
    restic
    usbutils # lsusb
    pciutils # lspci
    dig
    gnumake
    jq
    yq
    zip
    rar
    _7zz
    #
    goaccess
    duf

    # k8s tools
    kubectl
    kubernetes-helm
    awscli2 # awscli (v1) broken: pinned botocore/s3transfer mismatch (nixpkgs 2026-10-23)
    sops
    kubectl-ktop
  ];
}
