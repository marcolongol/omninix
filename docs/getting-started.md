# Getting started

From nothing to a machine running your fleet.

## Try it in a VM first

Any NixOS host can run as a virtual machine, so you can look around before
installing anything. You need an x86_64 Linux machine with Nix and flakes
enabled; it doesn't have to run NixOS. In an empty directory:

```bash
nix flake init -t github:marcolongol/omninix
git init && git add -A
```

Build the example host as a VM and start it:

```bash
nix run .#nixosConfigurations.example-host.config.system.build.vm
```

Log in as `example-user` with the password `omninix`, and run `omninix-info` to
see what the host was built from. Change a role, a profile or the host, and run
the command again to see the result. `sudo poweroff` stops the VM.

- Without a graphical session, use the terminal:
  `QEMU_KERNEL_PARAMS=console=ttyS0 nix run .#nixosConfigurations.example-host.config.system.build.vm -- -nographic`
  (`Ctrl-a x` quits).
- The VM keeps its disk in `example-host.qcow2`, in the directory you ran it
  from. Delete that file to start afresh.
- The VM ignores `hardware-configuration.nix`'s disks, so the placeholder is
  fine. Your own hosts run the same way, by name, but a VM doesn't have the
  host's SSH key, so secrets encrypted to that key won't decrypt in it.

If you like it, the same directory is your fleet: carry on from
[step 2](#2-make-it-your-machine).

## 1. Create the fleet

```bash
mkdir my-fleet && cd my-fleet
nix flake init -t github:marcolongol/omninix
git init && git add -A   # flakes only see files git knows about
```

You get:

```
flake.nix                                  inputs and the omninix block
hosts/example-host/default.nix             a machine
hosts/example-host/hardware-configuration.nix
users/example-user.nix                     a person's Home Manager config
roles/common.nix                           a role every host turns on
profiles/common.nix                        a profile every user turns on
```

## 2. Make it your machine

On the machine, rename the host and replace the placeholder hardware config:

```bash
git mv hosts/example-host hosts/laptop
nixos-generate-config --show-hardware-config > hosts/laptop/hardware-configuration.nix
```

The directory name is the host's name: it becomes
`nixosConfigurations.laptop`, and the hostname `laptop`.

## 3. Make it yours

Rename the user to your username, and set your git name and email in it:

```bash
git mv users/example-user.nix users/alice.nix
```

Then enable yourself on the host, in `hosts/laptop/default.nix`:

```nix
omninix.hostUsers.alice = {
  enable = true;
  extraGroups = ["wheel"]; # sudo
};
users.users.alice.initialPassword = "omninix";
```

The password is only used if the account doesn't exist yet. An existing one
keeps its own.

## 4. Build and switch

```bash
sudo nixos-rebuild switch --flake .#laptop
```

If the switch created your account, log in with `omninix` and run `passwd` to
change it. To keep passwords in your config instead, see
[Passwords and secrets](secrets.md).

## Next

- Turn on more roles, write your own: [Hosts, users, roles and profiles](pieces.md).
- Use the same user on a machine without NixOS:
  `home-manager switch --flake .#alice`.
- Add more pieces, each in one command (the directory is the piece's name):

  ```bash
  nix flake new -t github:marcolongol/omninix#host        hosts/server
  nix flake new -t github:marcolongol/omninix#darwin-host hosts/macbook
  nix flake new -t github:marcolongol/omninix#user        users/bob
  nix flake new -t github:marcolongol/omninix#role        roles/webserver
  nix flake new -t github:marcolongol/omninix#profile     profiles/gaming
  ```
