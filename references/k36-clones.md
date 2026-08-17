# R36S-branded K36 clones

A second verified data point, complementing the R40XX session in `SKILL.md`: a
device sold as an "R36S" (clear shell, dual analog sticks) that is actually a
**K36 clone** — 640×480 panel, running **ArkOS4Clone** with the `k36` device tree.
Everything below was confirmed on that hardware, not assumed.

## Identification

The stock device tree identifies as the generic `rockchip,rk3326-evb-lp3-v12` —
it names the reference board, not the device. What actually identifies the unit
is which ArkOS4Clone DTB produces a correct picture:

1. Flash ArkOS4Clone, select candidates via `dtb_selector` (or identify first with
   the maintainer's web-based [DTB Analysis Tool](https://lcdyk0517.github.io/dtbTools.html)
   against a `.dtb` copied off the stock BOOT partition)
2. The wrong DTB gives a blurry, shifted or black picture; the right one (`k36`
   here) is instantly crisp
3. Cross-check with `/sys/class/graphics/fb0/virtual_size` → `640,480`

## Flashing gotchas specific to these images

- **balenaEtcher rejects ArkOS4Clone images** ("disk image is corrupted"). The
  images are fine — use Rufus (DD mode) instead.
- A fresh ArkOS4Clone image ships **"unselected"**: no `Image` or `boot.ini` at
  the BOOT root. `dtb_selector` normally populates them; to do it by hand, copy
  to the BOOT root: `consoles/kernel/original/Image` → `Image`, plus
  `consoles/<model>/…-linux.dtb`, `…-uboot.dtb` and `boot.ini` for your model.
- **In-place edits fail on the FAT BOOT root** (`sed -i` and editors error on
  their temp files). Write whole files instead — from PowerShell,
  `[IO.File]::WriteAllText()` works where `sed` does not.

## Bad SD cards fail silently

One of two identical new 128 GB cards stored **different bytes than written
without ever reporting an error**: copying a known file produced the same size
but a different MD5, reproducibly. The card still quick-formats cleanly and
reports full capacity — a format proves nothing. Only a **write + read-back
verify** (hash a large file after copying it) catches this, and it is almost
certainly the failure mode behind many "my card corrupted itself" reports.
Verify every new card once before trusting it with an OS.

## Input: non-standard SELECT/START

On this clone's gamepad (a "GO-Super Gamepad"), SELECT and START report as
`BTN_TRIGGER_HAPPY1`/`BTN_TRIGGER_HAPPY2` — **codes 704/705**, not the standard
314/315. Face buttons are standard (304/305/307/308), d-pad 544–547. Anything
that hardcodes 314/315 for its exit combo cannot be exited on these devices;
handle both pairs.

Also: **EmulationStation grabs evdev exclusively while in the menu.** An input
diagnostic run over SSH sees zero events until a tool/game is launched and ES
lets go. Run key-code discovery *inside* a launched script, not beside ES.

## Networking without a compatible router

Clone Wi-Fi dongles are typically 2.4 GHz-only and often cannot join WPA3 or
5 GHz-only networks. A reliable fallback is a **Windows Mobile Hotspot** from the
PC (forced to 2.4 GHz). Two traps on the Windows side:

- Windows silently **shuts the hotspot down after ~5 minutes with no clients**.
  Registry fix: `HKLM\SYSTEM\CurrentControlSet\Services\icssvc\Settings\
  PeerlessTimeoutEnabled = 0` (DWORD), then restart the service.
- The dongle's driver power-save drops the link when idle. Disable it:
  `echo 0 > /sys/module/8188eu/parameters/rtw_power_mgnt` (module name varies:
  `8188fu` etc.), persisted via a conf file in `/etc/modprobe.d/`.

On the device side, the real network menu is **ES → OPTIONS → WIFI SETTINGS**
(current network, *Remote Services* + auto-start toggles = SSH, and *Activate
Existing Connection* to rejoin a known network). The "Wifi-Toggle" entry
elsewhere in Options is just a radio flip. Sleep/wake drops Wi-Fi and it does
not always rejoin on its own — *Activate Existing Connection* fixes it.

## Running your own framebuffer apps

The 640×480 panel is comfortable to target directly — python3 (shipped by
ArkOS-family firmware) writing to `/dev/fb0`, no SDL needed:

- Format is **32bpp BGRA**; take the line stride from
  `/sys/class/graphics/fb0/stride` rather than assuming `width × 4`.
- `smem_len` is a single page's worth beyond the visible area and
  `FBIOPUT_VSCREENINFO` refuses larger virtual sizes: **no double buffering, no
  vsync** on this panel. Design around it (avoid horizontal motion; redraw whole
  frames) instead of fighting it.
- Screenshot over SSH: `cat /dev/fb0`, then decode as raw BGRA — good enough to
  verify UI work without touching the device.
- **ES kills the whole process group of a tool when it exits.** A helper daemon
  started from a launch script dies silently with it — start daemons with
  `setsid nohup` if they must outlive the menu round-trip.
- There is **no RTC**. The clock resets every boot; if your app cares about
  time, sync it from a network peer.

## USB device mode is dead — do not chase it

The K36 clone's device tree has one active USB controller (dwc2 OTG,
`dr_mode = "otg"`). Gadget configuration on-device *appears* to work — the UDC
binds, an NCM network interface comes up — but the PC never enumerates anything
on either USB-C port with known-good cables. Host mode demonstrably works (USB
drive mounting), so the board almost certainly ties the OTG ID pin to the host
role in hardware. Hours were spent proving this. If you need PC connectivity on
one of these, use Wi-Fi; USB gadget networking is not achievable in software.
