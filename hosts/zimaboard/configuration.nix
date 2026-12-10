{ config, pkgs, ... }:

{
  imports = [
    ./hardware-configuration.nix
    ./networking.nix
    ./desktop-composition.nix
  ];

  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;

  networking.hostName = "nixos";
  nix.settings.experimental-features = [ "nix-command" "flakes" ];

  time.timeZone = "America/Vancouver";
  i18n.defaultLocale = "en_CA.UTF-8";

  services.xserver.enable = true;
  services.displayManager.sddm.enable = true;
  services.desktopManager.plasma6.enable = true;
  services.xserver.xkb = {
    layout = "us";
    variant = "";
  };
  ## Give the MacBook a separate Xfce desktop when it connects over RDP.
  services.xserver.desktopManager.xfce.enable = true;
  services.xrdp = {
    enable = true;
    # Keep the remote X11 session separate from Luke's local Plasma Wayland session.
    defaultWindowManager = "exec ${pkgs.writeShellScript "xrdp-xfce" ''
      unset WAYLAND_DISPLAY WAYLAND_SOCKET SESSION_MANAGER
      export GDK_BACKEND=x11 XDG_SESSION_TYPE=x11
      export XDG_CURRENT_DESKTOP=XFCE XDG_SESSION_DESKTOP=xfce
      exec ${pkgs.dbus}/bin/dbus-run-session -- ${pkgs.xfce4-session}/bin/xfce4-session
    ''}";
    openFirewall = true;
  };

  services.printing.enable = true;
  services.pulseaudio.enable = false;
  security.rtkit.enable = true;
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    alsa.support32Bit = true;
    pulse.enable = true;
  };

  # This board is intended to run as an always-on server.
  services.logind.settings.Login.IdleAction = "ignore";
  systemd.sleep.settings.Sleep = {
    AllowSuspend = "no";
    AllowHibernation = "no";
    AllowHybridSleep = "no";
    AllowSuspendThenHibernate = "no";
  };

  users.users.luke = {
    isNormalUser = true;
    description = "Luke Tych";
    extraGroups = [ "networkmanager" "wheel" ];
    packages = with pkgs; [
      kdePackages.kate
    ];
  };

  home-manager.useGlobalPkgs = true;
  home-manager.useUserPackages = true;
  home-manager.users.luke = import ../../home/luke.nix;

  users.groups.sharedFiles = {
    gid = 1000;
    members = [ "luke" ];
  };

  programs.firefox.enable = true;

  virtualisation.docker.enable = true;
  virtualisation.oci-containers.backend = "docker";
  virtualisation.oci-containers.containers.tunarr = {
    image = "chrisbenincasa/tunarr:latest";
    autoStart = true;
    ports = [ "8000:8000" ];
    environment = {
      TZ = config.time.timeZone;
    };
    volumes = [
      "/var/lib/tunarr:/config/tunarr"
      "/shared/tunarr-media:/media:ro"
    ];
  };
  systemd.tmpfiles.rules = [ "d /shared/tunarr-media 0755 root root -" ];
  networking.firewall.allowedTCPPorts = [ 80 443 8000 ];

  environment.systemPackages = with pkgs; [
    docker-compose
    git
    vim
    wget
  ];

  services.openssh.enable = true;
  services.tailscale.enable = true;

  # Serve PeerTube's canonical HTTPS hostname and proxy to its local HTTP port.
  # NixOS generates /etc/caddy/caddy_config and overrides the upstream unit's
  # /etc/caddy/Caddyfile path. Inspect the effective unit, not just its first page:
  # systemctl show caddy -p ExecStart -p ExecReload -p DropInPaths
  # Source of truth is this declaration; see docs/services/peertube-ingress.md for diagnosis.
  services.caddy = {
    enable = true;
    virtualHosts."peertube.ktrx.cards".extraConfig = ''
      reverse_proxy 127.0.0.1:9000
    '';
  };

  fileSystems."/shared" = {
    device = "/dev/disk/by-uuid/9c4e390e-decb-4aa6-a50f-f6d6c05f62cd";
    fsType = "btrfs";
    options = [ "subvolid=5" "nofail" ];
  };

  system.stateVersion = "26.05";
}
