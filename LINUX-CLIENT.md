# The Linux client: start here

For the Claude Code chat on the Linux PC. Written on 30 December 2026 by the chat on the Mac, which knows the rest of the project. Read this first, then the first 70 lines of [PLAN.md](PLAN.md) and its parts "A Linux server" and "A Mac server".

## Goal

A program for Linux that shows and controls another computer, as `remote/viewer` does on the Mac. It should feel as fast. The user wants to view their Mac from this PC. The chat on the Mac builds that server at the same time.

## Who does what

| | Chat on the Mac | Chat on the Linux PC |
|---|---|---|
| Builds | The Mac server | The Linux client |
| Branch | `mac-server` | `linux-client` |
| Own folder | `remote/mac` | `remote/linux-viewer` |

- Both branches start from `linux-server`. `main` only has what's released, and merging into it takes the user's word each time.
- `remote/core` belongs to both. Keep changes there small, in commits of their own, and say in the message what they're for. The other chat takes them over from GitHub.
- An old viewer or server has to go on working with a changed `core`. New messages get new numbers. Never change what an existing one means.
- Neither chat changes the other's folder.
- `PLAN.md` is long and both chats write in it. Give the client a part of its own there.

## What the user has settled

- **All code of the product is Blood.** No C, shaders or scripts of ours in it. Calling the system's libraries is fine. Tests may use other languages.
- **It works on the local network or a VPN only.** Never open a port to the internet. Unpaired devices get no reply.
- **PINs, passwords, keys pressed, copied text and names of copied files are never logged,** and never asked for in the chat. The user types them.
- **Ask before** installing or downloading software, changing system or security settings, and anything that interrupts the desktop, such as another resolution, logging out or a restart.
- **The user's own clipboard and screen are private.** Don't read the clipboard in tests, and take no screenshots of the desktop unless the user asks for it.
- **The GitHub repository is public** since 1 January 2027, so anyone can read what is pushed, on every branch. Don't put addresses, names of computers or e-mail addresses in it. Commit with the address that GitHub makes for this, which ends in `users.noreply.github.com`.
- **Simple words,** in the app, the documents and the chat. Say what was checked and what wasn't.
- **Keep the [changelog](CHANGELOG.md) up:** whatever someone who uses Mesmer can notice gets a line under "Unreleased", in the same commit as the change.
- **On hold:** testing controllers, and RDP.

## The PC

Fedora 45, installed, with GNOME on Wayland. A Radeon RX 7900 XTX has the monitor on it, 7680x2160 at 240 Hz. There's Intel graphics too. On the test system that ran before, the Radeon was `renderD129`. Check it again, as the numbers can change.

## Building

Blood is pinned to **0.0.22** in `remote/workspace.blood`. The [installer](https://github.com/anomalyco/blood) gets the newest one, and Blood then downloads the pinned one itself. It needs Clang 16 or newer. Moving to a newer Blood is a decision for both sides at once.

```bash
export PATH="$HOME/.blood/bin:$PATH"
cd remote
blood pkg fetch        # gets angiogram, once
blood check linux
blood test linux
blood build linux.main --release -o mesmer
```

`BLOOD_CC` in the README is only for building Linux programs on a Mac. Blood's reference for its library is in `~/.blood/toolchains/v0.0.22/share/skill`. The new package has to be added to `members` in `remote/workspace.blood`. `remote/stamp.sh` leaves out folders by name, so look at it when adding one.

Things about Blood that cost time here:

- Closures can't be stored. Names from a pattern can't be `mut`. `is` can't take tuples apart.
- `[x]` is an array. Write the type where a `Vec` is meant.
- What a `for` gives is borrowed: `.clone()` it to keep it.
- A file descriptor has to be closed on every way out: `defer ... close(move fd)`.

## How the connection works

- **The client waits, and the server calls it,** on UDP port 47800 (`remote.PORT`). The server knows the client's addresses from pairing.
- **Pairing:** the server's `pair ADDRESS` calls a client that's in pairing mode. Both show a code, and the user compares them.
- **Everything after that is encrypted.** `core/noise.blood` and `core/session.blood` do that, and `core/video.blood` puts pictures together again.
- **What to read:** `Door` and `watch` in `remote/viewer/main.blood` are the client's side of all this. `remote/linux/relay.blood` is the server's.
- **A server remembers one client.** Pairing it with the Linux client replaces the Mac. Tell the user before that.

## What's there, and what isn't

| Part | On Linux |
|---|---|
| Encryption, pairing, packets, rules for input, copying, sound and the pointer | In `core`, and used on Linux by the server |
| Decoding AV1, H.264 and HEVC | Angiogram 0.8.0 does it on the card, HEVC and AV1 also with 10 bits (`deep: true`). On this kind of Radeon under Fedora its pictures were exactly right. H.264 and HEVC need RPM Fusion's drivers |
| Decoded pictures that stay on the card | Not in angiogram on Linux: `Place` only has the Mac's kind. They come as `Nv12` in the computer's memory |
| Window, drawing, keyboard and mouse, sound out, the clipboard, menus | New |

**Which video comes from where:** Macs can't encode AV1. The Mac server is meant to send HEVC, also without HDR, as that's faster than H.264 on the Mac's chip. H.264 stays the way out for a viewer that can't decode HEVC. The Windows server sends H.264, and HEVC for HDR. The Linux server sends AV1.

- **Fedora's own drivers leave out H.264 and HEVC.** RPM Fusion has them, in `mesa-va-drivers-freeworld`. Ask before installing it. Without the card, angiogram decodes H.264 on the processor. How fast that is hasn't been measured for this.
- **In frames, HEVC now always means HDR** (`FrameInfo` in `core/video.blood`). HEVC in plain color needs an addition there. The chat on the Mac makes it, together with the server.
- **Angiogram is the user's own public repository.** Changing or pushing anything there takes the user's word.

## What to test with

1. **This PC's own Linux server** (`remote/linux`), over 127.0.0.1. It sends AV1, which works with Fedora's own drivers, so it's the quickest way to a first picture. The screen then shows itself inside itself, which is fine for a test. **Only watch in that setup:** keys that the client sends would come back to it.
2. **The Windows virtual machine on the Mac,** which sends H.264. It has to be paired anew for that, by the user.
3. **The Mac server,** once it works.

## Suggested order

1. **A program without a window** that pairs, receives, decodes and counts pictures. Measure how long AV1 takes on the card, with the copy to the memory. Once the drivers are there, measure HEVC and H.264 too.
2. **A window with the picture,** on Wayland without a toolkit. Look into how a picture gets to the screen without a copy, and measure the delay.
3. **Keyboard and mouse.** Super and Alt+Tab have to reach the other computer, which on Wayland takes the desktop's permission (`keyboard-shortcuts-inhibit`). Games need the mouse held (`pointer-constraints`, `relative-pointer`).
4. **What makes it useful every day:** resolution, the pointer's picture, sound, copy and paste, a list of computers.
5. HDR.

## To measure first: drawing with ferritin

The user wants numbers before deciding how the client draws (1 January 2027). This is a trial, for step 2 of the order above.

- **What it is:** [ferritin](https://github.com/sithtoast/ferritin) 0.3.5, the user's own public package for drawing. `ferritin.any` draws with Vulkan on Linux, and its tests passed on a Radeon like this one under Fedora 45. Its guide has a part about Linux.
- **What speaks against it:** converting the colors takes a small shader of ours, and all code of the product is Blood. **That rule still holds.** The trial may have one, in `experiments`, and not in `remote/linux-viewer`. The user decides after seeing the numbers.
- **What it can't do on Linux:** open a window, hear keys and the mouse, or show HDR. It draws in windows of X11 only, which GNOME shows through Xwayland. Pictures have to be copied from the computer's memory to the card.
- **Compare it with a way without a shader:** a Wayland window that hands GNOME the picture as it is (`NV12`), if GNOME takes that. Look into it, as it isn't known yet.
- **Measure for both,** at 1920x1080 and at 3840x2160: from the decoded picture to handing it over, from there to the screen, as the middle and the slowest 1%, and how much the processor does. Say how each was measured and what it leaves out, such as the time the monitor takes.
- **Use pictures made for the test,** in a window of its own. Ask before changing the resolution or going to full screen.

Then stop, and give the user the numbers in a small table with what you'd choose.

Work in small steps, and let the user try each one. Test without the real desktop where possible. Commit to `linux-client` as you go and push that branch, so that a problem with the PC costs nothing.
