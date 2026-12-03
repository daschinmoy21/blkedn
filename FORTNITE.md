# Fortnite on NixOS (Easy Anti-Cheat Linux v2)

Fortnite's Linux beta (2026-12-02) runs the Windows build through Proton, protected
by **Easy Anti-Cheat Linux v2**. EAC v2 only lets the game start when:

- **Secure Boot is on** and **TPM 2.0** measured the boot,
- the boot manager, the kernel **and every loaded kernel module** are signed by a
  key on Epic's list,
- the kernel runs with lockdown, forced module signatures, IOMMU (no passthrough)
  and kexec disabled.

A kernel NixOS builds is signed with *your* key at best, which Epic doesn't know.
So this config boots **CachyOS' prebuilt, CachyOS-signed `linux-cachyos-eac`
kernel** (via [nonetrix/nix-cachyos-kernel-eac][eac-flake]) through **CachyOS'
signed systemd-boot**, from its own firmware entry. Your normal NixOS generations
keep their own kernel and are not affected; you boot the EAC entry only to play.

## What's in the config

| File | What it does |
| --- | --- |
| `host/secureboot.nix` | Secure Boot via [Lanzaboote][lanzaboote] for the normal boot. **Off** until `blkedn.secureBoot.enable = true`. |
| `gaming/fortnite.nix` | `eac` specialisation with the CachyOS EAC kernel, NVIDIA swapped for the signed build, `fortnite-boot` command. |
| `pkgs/cachyos-eac-nvidia-open.nix` | CachyOS' **signed** NVIDIA open modules for the EAC kernel (620.73.04), unpacked verbatim. |
| `gaming/easyanticheat-eos.nix` | Pre-installs Epic's anti-cheat service (Epic's own installer can't run on NixOS). Enabled by the `eacSetup` flake input. |
| `host/virtualization.nix` | Drops `iommu=pt` in the EAC entry only (EAC requires `iommu.passthrough=0`). |
| `hw/nvidia.nix` | Unchanged for the normal boot; the EAC entry overrides the driver package. |

### NVIDIA (RTX 4050)

The EAC kernel has `CONFIG_MODULE_SIG_FORCE=y` and only trusts its built-in key,
so the NVIDIA module NixOS normally builds would be refused. Instead the EAC entry
loads `linux-cachyos-eac-nvidia-open`, which CachyOS builds and signs together with
the kernel, and pins the userspace driver to the **exact** same version
(620.73.04). The normal boot keeps nixpkgs' stable driver (595.x).
PRIME offload works the same way as in the normal boot: run the game with
`nvidia-offload` (or the launcher's "use dedicated GPU" option).

Two assertions stop the rebuild if the kernel and NVIDIA versions drift apart
(see **Updating**).

## Why Lanzaboote, and what about GRUB?

This machine uses **systemd-boot**, not GRUB, so GRUB isn't involved. The EAC
entry needs its own systemd-boot anyway, because EAC only trusts the
CachyOS-signed one. (On a GRUB system you'd need the same separate CachyOS
systemd-boot entry; GRUB can't be the EAC boot manager.)

With Secure Boot on, the firmware refuses anything unsigned, and plain NixOS
systemd-boot installs **unsigned** kernels on every rebuild. Lanzaboote is the
NixOS way to fix that: it signs the boot manager and builds signed UKIs on every
`nh os switch`, so nothing needs manual re-signing. It only manages `EFI/nixos`
and `EFI/Linux` on the ESP, so the CachyOS files in `EFI/cachyos-eac` are left
alone.

Key layout at the end:

```
db:  your sbctl key      -> verifies Lanzaboote + your NixOS UKIs (normal boot)
     CachyOS EAC CA      -> verifies CachyOS systemd-boot + EAC kernel (Fortnite boot)
     Microsoft keys      -> Windows, and the GPU's option ROMs (keep these!)
```

## Setup

Read each step before running it. Stage 1 changes nothing about how the laptop
boots; stage 2 touches firmware keys.

### 0. Before you start

- Know how to get into the BIOS (Acer: **F2** at the logo) and how to **turn Secure
  Boot off** again. That alone always gets the normal boot back.
- Changing Secure Boot keys changes TPM measurements. **BitLocker** (Windows
  dual boot) will ask for its recovery key once — have it ready. Any TPM-sealed
  secret has to be re-sealed.
- Acer firmware only unlocks the Secure Boot options after you set a
  **Supervisor Password** (Security tab). Remember it.

### 1. Merge, rebuild, create keys

```bash
nh os switch            # normal boot unchanged; adds the eac specialisation + tools
sudo sbctl create-keys  # keys in /var/lib/sbctl
```

Add the CachyOS EAC CA to the keys that will be enrolled:

```bash
CA=$(nix build --no-link --print-out-paths github:nonetrix/nix-cachyos-kernel-eac#cachyos-eac-signing-key)
sudo install -Dm644 "$CA/usr/share/cachyos-eac/cachyos-eac-ca.der" \
  /var/lib/sbctl/keys/custom/db/cachyos-eac-ca.der
```

### 2. Switch the normal boot to Lanzaboote

In `configuration.nix`:

```nix
blkedn.secureBoot.enable = true;
```

```bash
nh os switch
sudo sbctl verify
```

Everything under `EFI/nixos`, `EFI/systemd` and `EFI/BOOT` must show as signed.
Files under `EFI/cachyos-eac` (once installed) are signed by CachyOS, not you —
that's expected; **never** `sbctl sign` them. Reboot once with Secure Boot still
**off** to confirm the Lanzaboote boot works.

### 3. Put the firmware into Setup Mode

BIOS → Security → (set Supervisor Password if not set) → Secure Boot → **erase
the Secure Boot keys / "Erase all Secure Boot Settings"** so the firmware is in
Setup Mode. Save, boot NixOS, check:

```bash
sudo sbctl status        # Setup Mode: ✓ Enabled
```

Don't use an option that also wipes the forbidden database (dbx) if the
firmware offers them separately.

### 4. Enrol your key + Microsoft + CachyOS EAC CA

```bash
sudo sbctl enroll-keys --microsoft --custom
sudo sbctl list-enrolled-keys     # db: your Database Key, Microsoft, CachyOS EAC CA
```

**Keep `--microsoft`.** The RTX 4050's option ROM and Windows are signed by
Microsoft; without it the GPU or Windows can fail to start. Don't add
`--firmware-builtin` unless enrolment without it fails; on some boards it creates
duplicate entries and the board then refuses to boot.

### 5. Turn Secure Boot on

BIOS → Secure Boot **Enabled**. Boot NixOS, then:

```bash
bootctl status | grep -i 'secure boot'   # enabled (user)
```

If it refuses to boot: Secure Boot off, boot, `sudo sbctl verify`, fix, retry.

### 6. Boot the Fortnite entry

```bash
sudo fortnite-boot
```

It copies the current EAC kernel + initrd to `EFI/cachyos-eac`, creates the
"CachyOS EAC" firmware entry once, picks it for the **next boot only**, and
reboots. (If the CachyOS boot menu still shows NixOS selected, pick
**CachyOS (EAC)**.) The boot after that goes back to normal NixOS.

Inside the EAC session:

```bash
sudo cachyos-eac-verify   # every line [ OK ]
nvidia-smi                # RTX 4050, driver 620.73.04
```

Don't boot the "eac" specialisation from the normal NixOS menu — that one isn't
CachyOS-signed and EAC rejects it.

### 7. Anti-cheat service (one time)

The first launch fails with *"Easy Anti-Cheat service installation failed with
13"* until Epic's service is installed the NixOS way. In the EAC session, capture
the helper Epic extracts while launching Fortnite once (install it via Heroic /
the Epic launcher with Proton first):

```bash
mkdir -p ~/eac-setup
( while :; do cp -a /tmp/EasyAntiCheat_EOS_Setup.* ~/eac-setup/ 2>/dev/null; done ) &
# launch Fortnite, wait for the error dialog, then:
pkill -f 'cp -a /tmp/EasyAntiCheat'
mv ~/eac-setup/EasyAntiCheat_EOS_Setup.*/EasyAntiCheat_EOS_Setup ~/eac-setup/
```

Then uncomment the `eacSetup` input in `flake.nix` and:

```bash
nix flake lock
nh os switch
sudo fortnite-boot
```

The first launch after that shows **one polkit prompt** — accept it. After that:

```bash
systemctl status easyanticheat_eos.socket
cat ~/.cache/com.epicgames.easyanticheat/service.log   # "Running service"
```

The binary is Epic's: it stays in `~/eac-setup`, never in this repo.

## Everyday use

- Play: `sudo fortnite-boot`, launch with the dGPU.
- Rebuilds need nothing extra (Lanzaboote signs them). `fortnite-boot`
  re-copies the EAC kernel/initrd every time, so always use it rather than
  picking "CachyOS EAC" from the firmware menu after a rebuild or a
  `nix-collect-garbage`.
- The eval warning about `boot.extraModulePackages` being dropped from the EAC
  entry is from the upstream module; this config adds the signed NVIDIA modules
  back on top.

## Updating

`nix flake update nix-cachyos-kernel-eac` can move the EAC kernel to a new
CachyOS build. The NVIDIA modules are tied to that exact build, so the rebuild
**fails on purpose** with a `fortnite:` assertion until you bump:

1. `pkgs/cachyos-eac-nvidia-open.nix`: `kernelPkgver`, `hash`, `nvidiaVersion` —
   from `linux-cachyos-eac-nvidia-open` in
   `https://mirror.cachyos.org/repo/x86_64/cachyos/cachyos.db`.
2. `gaming/fortnite.nix`: `mkDriver` version + hashes to that `nvidiaVersion`
   (`nix store prefetch-file` the `.run`; `nix flake prefetch
   github:NVIDIA/{nvidia-settings,nvidia-persistenced,open-gpu-kernel-modules}/<ver>`).

CachyOS' mirror only keeps current packages, so a version that has rolled off
can't be fetched on a fresh machine — update both together.

## Undo

- Stop playing: just don't boot the EAC entry.
- Secure Boot off in BIOS → everything boots as before (Lanzaboote UKIs boot
  without Secure Boot too).
- `blkedn.secureBoot.enable = false` → back to plain systemd-boot.
- Remove `./gaming/fortnite.nix` from `configuration.nix` → no EAC entry.
  Clean up the ESP with `sudo rm -r /boot/EFI/cachyos-eac
  /boot/loader/entries/cachyos-eac.conf` and the firmware entry with
  `efibootmgr -b <num> -B`.

## Status / caveats

- Upstream EAC flake reports the full chain reaching the Fortnite lobby on **one
  AMD machine** (2026-12-02). This NVIDIA + Intel-PRIME variant is
  built and evaluated here but **not yet booted**.
- Epic's published list of recognised keys doesn't name CachyOS yet; it was
  accepted in practice, but that can change with any EAC update.
- Out-of-tree modules other than NVIDIA don't load in the EAC entry (only
  CachyOS-signed modules can).

[eac-flake]: https://github.com/nonetrix/nix-cachyos-kernel-eac
[lanzaboote]: https://github.com/nix-community/lanzaboote
