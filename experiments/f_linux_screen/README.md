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
- On a real PC (Fedora 45 live, GNOME, kernel 7.2.11, Mesa 26.2.3, VA-API 1.24, RX 7900 XTX, 3840 x 1080 at 60 Hz): it works.
  The user says the saved picture looks like the screen. It is half as wide and high on purpose.
  - The screen is XR30 (10 bits a color) in AMD's own arrangement, compressed, in 3 layers in one file (modifier 0200000028a37f04).
    The Radeon's video part takes it as it is.
  - 324 new pictures in 8 seconds, none gone too soon. The middle time and the worst, in milliseconds: taking one 0.02 and 0.07,
    handing it over 0.06 and 0.11, converting it 0.42 and 6.32. Why the worst is that slow isn't known.
  - The Radeon encodes only AV1 with Fedora's drivers, 8 and 10 bits, up to 8192 x 4352, also at a steady bitrate.
    The Intel chip (iHD 26.2.4) encodes AV1 and VP9, up to 8192 x 8192. Neither offers H.264 or HEVC there.
  - Only one part of the screen was in use, so there was no pointer of its own. Whether it was hidden or drawn into the picture
    isn't known.
- The first version left the picture to the administrator, and image viewers froze on it. Now it goes to whoever used `sudo`.
