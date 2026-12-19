# A new user's Home Manager config: their home on every host that enables
# them (omninix.hostUsers.<name>), and homeConfigurations.<name>.
{pkgs, ...}: {
  # The Home Manager release this home started on. Keep it when you update.
  home.stateVersion = "26.11";

  # profiles.common.enable = true;
  home.packages = [pkgs.ripgrep];
}
