{
  pkgs,
  ...
}:

{
  imports = [
    ./hardware-configuration.nix
    ./vpn.nix
    ./powermanagement.nix
    ./desktop.nix
    ./aerothemeplasma.nix
    ./plasma-xdg-data-dirs
    ./shell.nix
    ./flatpak.nix
    ./locale.nix
    ./gaming.nix
    ./dev.nix
    ./teamclaude.nix
    ./logitech-battery-uhid.nix
    ./kernel
  ];

  nixpkgs.config.allowUnfree = true; # allow unfree packages
  hardware.enableRedistributableFirmware = true; # allow unfree firmware
  # nixos-hardware sets amdgpu.dcdebugmask=0x10 (disable PSR) by default; testing without it
  hardware.amdgpu.dcDebugMask.disablePsr = false;
  nix.settings.trusted-users = [
    "root"
    "@wheel"
  ];

  environment.etc.hosts.enable = false;

  boot.binfmt.emulatedSystems = [ "aarch64-linux" ];
  boot = {
    loader = {
      grub = {
        enable = true;
        efiSupport = true;
        device = "nodev"; # "nodev" is used for UEFI
        configurationLimit = 50;
        theme = "${pkgs.kdePackages.breeze-grub}/grub/themes/breeze";
        memtest86.enable = true;
      };
      efi = {
        canTouchEfiVariables = true;
      };
    };

    kernelParams = [
      "amdgpu.cwsr_enable=0" # thanks to amd and their shitty driver, https://community.frame.work/t/attn-critical-bugs-in-amdgpu-driver-included-with-kernel-6-18-x-6-19-x/79221
      # HP TB Dock G2 (MST hub) fails sideband handshake + link training over
      # USB4 DP tunnel (amdgpu "Failed to ack MST event", "enabling link failed: 15").
      # Force SST everywhere; single monitor still works via the dock's first DP output.
      "amdgpu.mst=0"
      # Raise GTT (GPU-accessible system RAM) from the default ~50% of RAM to 20 GiB,
      # so LM Studio/llama.cpp (Vulkan) can fully offload bigger models. Units: 4 KiB pages.
      "ttm.pages_limit=5242880"
      "ttm.page_pool_size=5242880"
    ];
    blacklistedKernelModules = [
      "hid_lg_g15" # breaks internal screen brightness control when external logitech z10 speakers are connected
    ];
    kernel.sysctl = {
      "kernel.core_pattern" = "/dev/null"; # disable coredumps
      "vm.swappiness" = 30; # prefer dropping page cache over swapping out anon memory
    };

    initrd.luks.devices."luks-baccf639-6b86-41fe-8ec3-a2ecb815b6a1".device =
      "/dev/disk/by-uuid/baccf639-6b86-41fe-8ec3-a2ecb815b6a1";
  };

  networking = {
    hostName = "ramapraca";
    networkmanager.enable = true; # + wpa-supplicant that is already enabled in nixos-hardware framework module
  };

  # Compressed swap in RAM, used before the disk swap partition (higher priority)
  zramSwap.enable = true;

  # Thunderbolt
  services.hardware.bolt.enable = true;

  # Firmware updates (Framework BIOS + possibly the HP dock via LVFS)
  services.fwupd.enable = true;

  nix = {
    gc = {
      automatic = true;
      options = "--delete-older-than 30d";
    };

    settings = {
      experimental-features = [
        "nix-command"
        "flakes"
      ];
      auto-optimise-store = true;

      # binary cache
      substituters = [
        "s3://nix-store?profile=seaweedfs-motyka-pro&scheme=https&endpoint=s3.motyka.pro"
      ];
      trusted-public-keys = [ ];
    };
  };

  # Enable CUPS to print documents.
  services.printing.enable = true;

  # Enable sound with pipewire.
  services.pulseaudio.enable = false;
  security.rtkit.enable = true;
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    alsa.support32Bit = true;
    pulse.enable = true;
    wireplumber = {
      enable = true;
      # Disable handsfree profile autoswitch
      extraConfig."51-disable-bluetooth-hfp" = {
        "bluetooth_policy.policy" = {
          "media-role.use-headset-profile" = false;
        };
      };
    };
  };

  # Define a user account. Don't forget to set a password with ‘passwd’.
  users.users.artur9010 = {
    isNormalUser = true;
    description = "Artur Motyka";
    extraGroups = [
      "networkmanager"
      "wheel"
      "dialout" # access to serial ports
      "gamemode" # see man gamemoded
    ];
  };

  environment.systemPackages = with pkgs; [
    nixfmt
    nixpkgs-manual
    cifs-utils
  ];

  security.sudo-rs.enable = true; # replace sudo with sudo-rs

  programs.ssh.startAgent = true; # enable ssh agent

  # This value determines the NixOS release from which the default
  # settings for stateful data, like file locations and database versions
  # on your system were taken. It‘s perfectly fine and recommended to leave
  # this value at the release version of the first install of this system.
  # Before changing this value read the documentation for this option
  # (e.g. man configuration.nix or on https://nixos.org/nixos/options.html).
  system.stateVersion = "25.05"; # Did you read the comment?
}
