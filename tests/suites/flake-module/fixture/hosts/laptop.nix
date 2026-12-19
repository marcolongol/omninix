{
  system.stateVersion = "26.11";
  omninix.hostUsers.alice.enable = true;
  users.users.alice.hashedPassword = "$y$fake";
  roles.docker.enable = true;
}
