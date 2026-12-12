# XREAL 120 Hz

KernelSU module for the XREAL One Pro on a Galaxy Z Fold8: 1080p at 120 Hz on every connect, in
DeX and in screen mirroring, with apps drawing at 120 fps.

Cut down from [Ilkygul/dex-display-control](https://github.com/Ilkygul/dex-display-control) to the
parts the glasses need. Root required; tested on one phone only (below).

## What it fixes

| Problem | Cause | Fix |
|---|---|---|
| No picture after loading root | The soft reboot leaves the old display composer running, and it ignores new displays | Composer restarted during the soft reboot |
| DeX offers 60 Hz only | Samsung's DisplayPort driver filters DeX to 50-60 Hz | Samsung's "high resolutions for external desktop" switch turned on |
| Glasses start at 90 Hz | The composer takes the glasses' preferred mode at connect | `vendor.display.hdmi_cfg_idx=1920:1080:120:1`, then one reconnect |
| Apps draw 60 fps at 120 Hz | Apps follow the phone panel's clock, which DeX holds at 60 Hz | Glasses made SurfaceFlinger's pacesetter |

Other monitors are left in their own default mode. Glasses modes without 1080p 120 Hz (ultrawide)
are left alone too.

## Install

```sh
sh build.sh        # or take the zip from a release
```

KernelSU Manager > Modules > Install from storage, then load root again or reboot.

## Use

```sh
X=/data/adb/modules/xreal-display/xreal.sh
su -c "sh $X status"       # mode in use, modes offered, who clocks the apps
su -c "sh $X hz 90"        # 60, 90 or 120; remembered
```

Log: `/data/adb/xreal-display/log`.

## Notes

- A mode change reconnects the glasses (about 5 s). SurfaceFlinger never changes an external
  display's mode after it connects.
- `vendor.display.hdmi_cfg_idx` must be `W:H:HZ:1`. Any other value, such as a plain index,
  crash-loops the composer until the phone reboots.
- The pacesetter call numbers (84 and 85) belong to this firmware and may differ on others.
- The high-resolution switch is the call described in
  [HzUnlock's research notes](https://github.com/npfp222/HzUnlock/blob/main/research/docs/monitor-mode-control.md).
  `src/DexHighRes.java` is this module's own helper for it.

## Tested on

Galaxy Z Fold8 (SM-F971B), One UI 9 / Android 17, build F971BXXS3AZIJ, kernel 6.12.58,
KernelSU samsung-v2.2, XREAL One Pro, on 2026-12-12: DeX at 120 Hz and switching 120 / 90 / 120.
Not yet tested: a full reboot with the module installed, and screen mirroring with it running.

## License

MIT, see [LICENSE](LICENSE).
