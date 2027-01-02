# Mesmer

See and control a Windows PC from a Mac, from its sign-in page on. A Linux PC too, as an early version. Written in [Blood](https://github.com/anomalyco/blood).

- **Made for short delays:** the graphics card in the PC encodes the picture, and the Mac's video chip decodes it. Stats for Nerds shows how long each step takes.
- **HDR,** if the PC's screen is in HDR and the Mac's can show it.
- **Windows Hello stays on:** type the PIN on the PC's own sign-in page, or unlock the PC with Touch ID on the Mac.
- **Shared between both:** sound, and copied text, pictures and files.
- **Resolution and zoom** of the PC can change to suit the Mac, and go back afterwards.
- **Game controllers** on the Mac show up on the PC. This is only tested in a virtual machine so far.

## Before you use it

- **Only use it on your own network or a VPN.** Everything is encrypted, with the Noise protocol, but Blood's cryptography has not been audited, and this program can control the whole PC.
- **Windows Defender may remove the server.** The [guide](remote/README.md#set-up-the-pc-once) says why, and what allowing it means.
- **The programs for Windows and Linux aren't signed.** Each release lists the SHA-256 of its files, to check what you downloaded. The Mac app is signed.
- **The Linux server is new.** It has only run on one PC so far, and it can do less than the one for Windows.

## What it needs

- A Mac with Apple silicon. For a Linux PC, one with an M3 or later, as its picture is in AV1
- A PC with 64-bit Windows 10 or 11, and a graphics card that can encode video
- Or a PC with 64-bit Linux (x86-64), and a graphics card that can encode AV1

Download it under [Releases](https://github.com/sithtoast/mesmer/releases), or [build it](remote/README.md#build-it).

## Where things are

- [**The guide**](remote/README.md): setting up, pairing, daily use, and how it's kept safe
- [`remote`](remote): the source of all the programs
- [`CHANGELOG.md`](CHANGELOG.md): what's new in each version
- [`PLAN.md`](PLAN.md): notes from building it, with measurements
- [`experiments`](experiments): small tests from before there was a program

## License

[MIT](LICENSE)
