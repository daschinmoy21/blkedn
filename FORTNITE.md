# Fortnite on NixOS (Easy Anti-Cheat Linux v2)

Fortnite's Linux beta runs the Windows build through Proton under **Easy Anti-Cheat
Linux v2**, which only starts the game with Secure Boot on, a TPM-measured boot and a
kernel + modules signed by a key it recognises.

`gaming/fortnite.nix` (ported from [hilorioze/nixos-dotfiles][ref], an Intel + NVIDIA
laptop running the same setup) makes the **everyday kernel** Universal Blue's
(Bazzite's) prebuilt, signed one. Bazzite is on Epic's tested list. There is no
separate boot entry: every boot can play.

```
firmware (factory keys, Microsoft 3rd-party CA)
  -> EFI/debian/shimx64.efi        signed by Microsoft
  -> EFI/debian/grubx64.efi        Debian-signed systemd-boot
  -> ublue kernel 7.3.6-ogc        signed by Universal Blue, trusted via MOK
  -> NVIDIA open 620.73.04 modules signed with the kernel
```

Your firmware keys are never touched: no Setup Mode, no key erasing, no Lanzaboote.

## Setup

### 1. Rebuild

```fish
nh os switch /home/crimxnhaze/blkedn-fortnite
```

This boots the ublue kernel and NVIDIA 620 from now on, with Secure Boot still off.
Reboot once and check that everything works (Wi-Fi, suspend, the dGPU).

### 2. Enrol the ublue key and add the shim boot entry

```fish
sudo fortnite-setup
```

It asks for a one-time password (use `universalblue`), queues the ublue key, and
creates a **NixOS (shim)** firmware boot entry, first in the boot order.

Reboot. A blue **MokManager** screen appears: *Enroll MOK → Continue → Yes →* type
the password *→ Reboot*.

### 3. Turn Secure Boot on (the only BIOS trip)

Press F2 at the Acer logo. Under Security, set a Supervisor Password if the Secure
Boot option is greyed out. Under Boot, set **Secure Boot: Enabled**. Save and exit.

```fish
bootctl status | grep -i 'secure boot'   # enabled
mokutil --sb-state                       # SecureBoot enabled
```

### 4. Play

Open the **Epic Games Launcher** (Epic's official Linux launcher, `epic-games-launcher`
from the `nixpkgs-epic` input), install Fortnite and run it on the dGPU
(`nvidia-offload`). The launcher downloads GE-Proton itself. The first launch
installs Epic's anti-cheat service;
`gaming/fortnite.nix` creates the `/usr/lib/systemd/system` and `/usr/local/bin`
directories it writes to. Accept the polkit prompt.

## Good to know

- **Old generations:** NixOS generations from before this change have unsigned
  kernels. Once Secure Boot is on they won't boot; turn Secure Boot off in the BIOS
  if you need one.
- **Windows (BitLocker):** turning Secure Boot on changes TPM measurements, so
  BitLocker asks for its recovery key once.
- **Lockdown:** `lockdown=integrity` blocks hibernation, raw MSR writes and unsigned
  modules. This config uses only S3 suspend, and NVIDIA is the only out-of-tree module.
- **Kernel updates:** `nix-update --flake ublue-kernel --use-update-script` bumps the
  kernel and NVIDIA together in `pkgs/ublue-kernel/sources.json`.
- **Boot order:** `boot.loader.efi.canTouchEfiVariables` is off, so rebuilds never
  move NixOS (shim) out of first place.

## Undo

- Secure Boot off in the BIOS: everything still boots.
- Remove `./gaming/fortnite.nix` from `configuration.nix` and put `iommu=pt` back in
  `host/virtualization.nix` to return to the nixpkgs kernel. Remove the firmware
  entry with `sudo efibootmgr -b <num> -B` and the key with
  `sudo mokutil --delete <cert>`.

[ref]: https://github.com/hilorioze/nixos-dotfiles/tree/a11855597139512dc41ff3cc84f9a664da8432ec
