# My fleet

Built with [OmniNix](https://github.com/marcolongol/omninix).

1. On the machine, replace `hosts/example-host/hardware-configuration.nix`
   with the output of `nixos-generate-config --show-hardware-config`.
2. Rename `hosts/example-host` to the machine's name, and `users/example-user.nix`
   to your username (update `omninix.hostUsers` and `users.users` in the host to
   match).
3. `sudo nixos-rebuild switch --flake .#<host>`
4. If the switch created your account, log in with the password `omninix` and
   change it with `passwd`.

Add more with `nix flake new -t github:marcolongol/omninix#<template> <dir>`,
where the template is `host`, `darwin-host`, `user`, `role` or `profile`.
