# Experiment: a mouse that never moves

Without a mouse that Unreal Engine counts, things in Fortnite's lodge don't react to the pointer. This is a driver for such a mouse, written in Blood. It runs outside the kernel, in a process of its own, below Microsoft's `mshidumdf.sys`.

- `main.blood`: the driver. It describes a mouse and lets every read wait forever.
- `hold/`: adds the mouse for as long as it runs. The server would do the same.
- `trial/`: stands in for Windows' driver framework and prints what the driver does.
- `BloodMouse.inf`: Windows' setup file for it. `NTARCH` becomes `NTamd64` or `NTarm64`.
- `pc/mouse-test.ps1`: signs, installs, tries and removes the driver on a PC. It deletes the certificate's secret key before Windows trusts the certificate, and undoes everything if any step fails. `remote/out/blood-mouse-test.zip` has it with the built files.

## Results, 27 December 2026

- **Builds** for x64 and ARM64. The ARM64 one needed a few C helpers for the runtime that the VM lacks. The x64 one, for the real PC, didn't.
- **Works against the stand-in:** the x64 driver, run in the VM, registered, made its device and answered every question correctly.
- **ARM Windows refuses to install it.** Windows 11 build 26300, Secure Boot on, test mode off: `0x800B0109`, "certificate does not belong to Trusted Root Certificates, and Code Integrity is enforced". The certificate was in both Trusted Root and Trusted Publishers, and Windows' general check accepted it. With less trust, it's refused as well.
- **Works on the real PC (x64, Windows build 29728), 27 December:** `mouse-test.ps1 install` ran from start to finish without test mode. Windows accepted the driver, the mice that count for Unreal games went from 2 to 3, and the mouse went away with its program. The user then reported that our mouse works in Fortnite. [HIDMaestro](https://github.com/hifihedgehog/HIDMaestro/blob/master/sdk/HIDMaestro.Core/Internal/DriverSigningPolicy.cs) reports the same difference between x64 and ARM64.
- **Works in Windows itself:** with test mode on and Secure Boot off, ARM Windows installed it and ran it. The mouse appeared right away, Windows called it a working "HID-compliant mouse", and `server.exe devices` counted one more mouse for Unreal games. It went away when the program closed, and within 0.1 seconds when it was killed. No problems logged.
- **Undone afterwards:** driver, certificate and test mode are gone from the VM, and Secure Boot is on again.
- **Not known:** how anti-cheat treats it over time, and whether Windows updates keep accepting it.
- **`SwDeviceCreate` needs its callback in a real program file.** From PowerShell it fails with `0x8007007E`.

- **The test script, in the VM:** ARM Windows refused the driver again, and the script undid everything. Altered copies that skip the refusal ran the later steps, the undo and `remove`.

The driver is now part of the product, in `remote/mouse`, and `server.exe mouse on` replaces what this script installed.
