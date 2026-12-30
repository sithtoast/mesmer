# Can Mesmer see a Linux screen?

A test for a possible Linux server. It takes the screen's picture straight from the graphics driver (DRM), hands it to the card's
video part (VA-API) without copying it, and lets the card turn it into the kind of picture that encoders take. It says what the card
can encode and how long each step takes. It doesn't encode anything yet.

It changes nothing on the PC. It writes one file, `screen.bmp`, where it is started: the last picture of the screen, so that one can
see whether the colors and the arrangement are right. Whatever is on the screen then is in it.

    sudo ./linux-screen        # watches for 8 seconds; another number of seconds can follow

It needs `sudo`, because the kernel shows the screen's memory only to administrators, and `libdrm.so.2`, `libva.so.2` and
`libva-drm.so.2`, which Fedora's desktop has.

## Building it on the Mac

    BLOOD_CC=... BLOOD_CPU=generic blood build linux_screen.main --release --target x86_64-unknown-linux-gnu -o linux-screen

`BLOOD_CC` is a script that runs clang with `--sysroot` and `-fuse-ld=lld` on a folder with Linux's C library, as Heparin's
`docker/build` does. The three libraries can be empty stand-ins with the right names, since only the PC needs the real ones.

## What came out

- On the Mac, in a container, with stand-ins that check every number they are given: all steps run, and the saved picture is right.
  Real libva 2.24 and libdrm have every function that is called. This says nothing about real cards.
- On a real PC with Fedora 45 and a Radeon: it ran and saved a picture, but image viewers froze on it. The file belonged to the
  administrator, so they couldn't read it. The test now gives it to whoever used `sudo`. What it printed isn't noted here yet.
