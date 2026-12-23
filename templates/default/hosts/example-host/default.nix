# A host: becomes nixosConfigurations.example-host (rename the directory to
# rename the host; that's also its hostname).
{
  imports = [./hardware-configuration.nix];

  system.stateVersion = "26.11";
  boot.loader.systemd-boot.enable = true;

  roles.common.enable = true;

  # Users on this host. Groups are opt-in: wheel means sudo.
  omninix.hostUsers.example-user = {
    enable = true;
    extraGroups = ["wheel"];
  };

  # Only used when the account is first created. Everyone knows it: change it
  # with `passwd` after the first login.
  users.users.example-user.initialPassword = "omninix";
}
