# Changelog

What's new in each version of Mesmer, newest first. 0.11.0 is the first that can be downloaded. Those before it were only built and used at home.

## Unreleased

## 0.12.0 - 2027-01-02

The Windows server takes the name Mesmer too.

- On Windows, the folder in Program Files and the service are called Mesmer now, and no longer Blood Remote. `server.exe install` moves them and keeps the pairing. If the new service doesn't keep running, it goes back to the old one.
  - Do this at the PC, as the connection ends meanwhile.
  - An exclusion in Windows Defender for the old folder doesn't cover the new one.
- `server.exe uninstall` also removes the empty folder, unless it was started from there.
- Built with Blood 0.0.30. The programs are about a fifth smaller, and work as before.

## 0.11.0 - 2027-01-01

The first version to download: an app for the Mac, a server for Windows, and an early server for Linux.

- New: a server for Linux, as an early version. It sends the picture in AV1, also of the lock screen, and takes the keyboard and the mouse. With GNOME, the Mac can also choose the PC's resolution, and text, pictures and files can be copied both ways.
  - It needs a graphics card that can encode AV1, and a Mac with an M3 or later.
  - Sound, HDR, controllers, zoom and unlocking with Touch ID don't work there yet, and it doesn't start with the PC by itself.
  - It has only run on one PC so far, with Fedora 45, GNOME and a Radeon RX 7900 XTX. Copying was only tested without a real GNOME.
- Stats for Nerds says whether the picture is in HDR, and how bright the PC's screen and the Mac's can go.
- The Mac app is signed, and checked by Apple. The programs for Windows and Linux aren't signed.
- Uses [Angiogram](https://github.com/sithtoast/angiogram) 0.8.0.
- The server for Windows works as in 0.10.0.
- Mesmer is free software now, under the MIT License.

## 0.10.0 - 2026-12-29

Unlock the PC with Touch ID.

- New: if you keep the PC's PIN on the Mac, a touch unlocks the PC. Click the lock in the control strip, or press Control-Option-Command-U. It's off until you turn it on.
  - The PIN is stored only on the Mac, encrypted to its Secure Enclave. It's sent only while Windows asks for it, and once for each touch. If Windows doesn't accept it, Mesmer deletes it.
  - Both sides need this version.
- Fixed: if a viewer came back at once, the PC could be left with the zoom of a borrowed resolution instead of its own.

## 0.9.0 - 2026-12-29

Magnify the picture, and see how long each step takes.

- New: magnify a part of the picture, up to 8 times. Pinch, double-tap with two fingers, or hold Control-Option-Command and press plus or minus, or scroll. The part follows the mouse.
- New: Stats for Nerds, a small window on the control strip. It has the numbers that were in the title bar, also in games and in full screen. The title bar has the PC's name now.
- New: a red phone waits with you until the PC calls, and its receiver rattles when it does.
- Windows' zoom is in the control strip, too.
- Fixed: letting go of Command last, after one of Mesmer's own shortcuts, opened the Start menu.
- The server works as in 0.8.0.

## 0.8.0 - 2026-12-28

Several PCs, and a watch for an icon.

- New: the Mac remembers up to 8 PCs, each with a name and settings of its own. One Touch ID is enough for all of them. Switch in the PC menu or in the control strip.
- New: an icon, a watch with a spiral for a face.
- Pairing, naming and forgetting PCs are in one window now, and so is the list of them. Before, the one for pairing came up empty and cut off.
- About Mesmer shows which version of Blood built it, and which packages are in it.
- The video is decoded with [Angiogram](https://github.com/sithtoast/angiogram) 0.3.1 instead of Mesmer's own code. The pictures are the same, and it takes as long as before.
- Fixed: macOS could give the keyboard to another app right after Mesmer opened, so that the PC got no keys until a click.
- The server works as in 0.7.1. To build it, the PC needs neither git nor the internet now.

## 0.7.1 - 2026-12-28

HDR on AMD's graphics cards, and the control strip.

- New: a control strip like the one in Mac OS 9, at the bottom left of the picture. Each icon shows how something is, and has a menu. The picture goes on while one is open.
- Fixed: with AMD's cards, a PC in HDR was shown in plain color, as no way to HDR video got the colors right. Now there's one that does.

## 0.7.0 - 2026-12-28

HDR.

- New: if the PC's screen is in HDR, the Mac shows it in HDR. What's plain white in Windows is the Mac's plain white. It needs this version on both sides, a card in the PC that can encode HEVC with 10 bits, and a Mac screen that can show HDR.
- Fixed: a PC in HDR looked washed out. Without HDR on the Mac, it's turned into proper plain color now.
- `server.exe check` measures the colors of each way to HDR video on the PC's graphics card.

## 0.6.0 - 2026-12-28

The first version with a number.

- Both programs have the same version now, and a build number. About Mesmer shows the Mac's and the PC's, and the Mac says so if they differ.

## Before that (2026-12-24 to 2026-12-27)

Mesmer was called Blood Remote until 27 December. By then it had the live picture from the sign-in page on, the keyboard and the mouse, Game Mode, sound, game controllers, copying of text, pictures and files, the choice of resolution, and a way through bad networks.
