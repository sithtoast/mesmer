# Mesmer, a fast remote desktop in Blood: build plan

Updated 29 December 2026, for 0.10.0. Milestones 1 to 4 are built and in use on the real PC, over Wi-Fi. So are copying text, pictures and files, choosing the resolution and Windows' zoom, HDR, the PC's own mouse for games, the control strip, and unlocking with Touch ID. Not tried there: Tailscale and a second PC. On hold at the user's wish: trying controllers, and RDP mode.

**Name:** Mesmer since 27 December 2026, before that Blood Remote. What you see has the new name. The folder in Program Files, the service `BloodRemote`, the mouse driver, `~/.blood-remote` and the app's identifier `local.blood-remote.viewer` keep the old one, so that updates find the pairing.

**Versions:** in git since 28 December 2026, in `~/Dev/mesmer` on the Mac. Since 30 December 2026 also in a private repository on GitHub, for the work on the Linux PC. The first commit is the state before version numbers. The release number is in `remote/core/version.blood`, and the build number is the number of commits. The [README](remote/README.md#which-version-is-it) has the rest.

## Goal

Control a Windows PC from a Mac with a Parsec-like feel, while Windows' "only allow Windows Hello sign-in" setting stays on.

- **All our code is Blood.** No C shims and no third-party libraries. It still calls Windows, macOS and GPU driver APIs.
- **Fast enough to forget it's remote.** Targets are below.
- **Hello stays on.** You unlock Windows by typing your Hello PIN on its real lock screen.

**Assumptions to confirm:** the PC runs 64-bit Windows 10 or 11 and has a GPU with a hardware video encoder. The Mac is Apple Silicon. Both are on the same LAN or VPN.

**Not in the first version:** connecting through home routers without a VPN, several viewers at once, other client platforms. File transfer was on this list too, but has been added since.

## Main decision: our own protocol first, RDP later

RDP would let existing apps connect, but it adds a lot of protocol work that doesn't help latency. So the fast mode comes first, and RDP is added as a second way in at milestone 5. RDP would not break the Hello goal: our server could check its own separate password instead of the Windows one.

Until then, **only our Blood client can connect**. Capture, encoding, input and the lock-screen service are kept separate from the connection layer, so both modes can share them.

## How it works

```
Windows PC                                         Mac
screen -> capture -> convert -> encode  == UDP ==>  decode -> draw -> display
          (frames stay in GPU memory)               (frames stay in GPU memory)
keyboard/mouse injection               <== UDP ==   keyboard/mouse
```

| Part | Approach | Blood support |
|---|---|---|
| Capture | Windows Desktop Duplication | Through COM, using Blood's `@indirect` function-pointer calls |
| Encode | Hardware H.264: no B-frames, no lookahead, no regular keyframes | Same. Start with Media Foundation because it covers NVIDIA, AMD and Intel. Call the GPU vendor's API directly if that's too slow |
| Network | Our own UDP protocol. Always favor the newest frame; never queue old ones | UDP exists on both systems |
| Encryption | Standard Noise IK handshake (X25519, ChaCha20-Poly1305, SHA-256) | The building blocks are in `std.crypto`; we write the handshake |
| Decode | Apple VideoToolbox | Through [angiogram](https://github.com/sithtoast/angiogram), a package in Blood |
| Draw | Our own Metal window, with Apple's Core Image converting the color | Proven in experiment C with no C and no shader. `pkg/ui` has no documented video surface and uses Objective-C inside, so we skip it for the stream |

Blood's `pkg/quic` is ruled out because it wraps C libraries (ngtcp2 and OpenSSL).

### What makes it feel fast

1. Frames never get copied to the CPU before encoding or after decoding.
2. The Mac draws the mouse cursor itself, so it moves without waiting for video.
3. Input goes out immediately in its own packets, never behind video.
4. There is no video buffer. A late frame is dropped, not shown late.
5. When packets are lost, resend only if there's time. Otherwise ask for a recovery frame.
6. Bitrate drops as soon as delay starts rising, before packets are lost.

## Speed targets

These are targets I've set for 1440p at 60 fps on wired LAN, not measurements.

| Stage | Typical |
|---|---|
| Capture and convert | 2 ms |
| Encode | 5 ms |
| Network | 1 ms |
| Decode | 4 ms |
| Draw | 1 ms |
| **Total added, before waiting for the screen to refresh** | **13 ms, and under 25 ms for 99% of frames** |

For comparison, Parsec claims 7 ms added on its own wired LAN test. Every frame carries timestamps from the first milestone on, so we can see which stage is slow. We'll check the total by filming both screens in slow motion.

## Milestones

### 0. Four small experiments

Throwaway programs that test the parts most likely to sink the project.

| Experiment | Passes if | If it fails |
|---|---|---|
| **A. Lock screen** (PC) | A Blood program running as SYSTEM shows the lock screen and types the PIN, with Hello-only on | The Hello goal doesn't work this way. Stop and rethink |
| **B. Capture and encode** (PC) | 1440p60 stays on the GPU and takes 7 ms or less | Try the GPU vendor's encoder API |
| **C. Decode and draw** (Mac) | A test video plays through VideoToolbox and Metal in 5 ms or less, with no C | Decide whether a small Objective-C shim is acceptable |
| **D. Network** (both) | Encrypted UDP at 50 Mbps for 10 minutes, with no pauses over 5 ms caused by Blood | Move the time-critical work to dedicated threads |

#### Experiment C results (24 December 2026)

Blood 0.0.22 on an M5 Pro Mac, 1440p at 60 fps, display sync on. Milliseconds from having the frame's bytes to having it drawn, from six short runs.

| Clip | Median per run | 99% of frames | Target 5 ms |
|---|---|---|---|
| Desktop-like, 2 Mbps | 3.1 to 5.0 | 4.4 to 6.5 | Met |
| Game-like, 51 Mbps | 5.0 to 5.6 | 8.8 to 11.1 | Just missed |

- Decoding uses the hardware decoder, and the picture was checked against the original.
- Asking the decoder for ready-made BGRA color is slower on heavy video. Keep its native NV12 and let Core Image convert.
- **Frames appear about 25 ms after decoding starts.** Around 19 ms of that is macOS holding the finished frame, far more than decode and draw together. Turning display sync off gave about 19 to 23 ms in one run, but uneven motion. Cutting this wait is now the main job on the Mac side, in milestone 3.

Code: [experiments/c_video](experiments/c_video/README.md)

#### Experiment A status

**Passed in a virtual machine on 24 December 2026.** It never ran on the real PC, because milestone 4 answered the same question there: signing in from the Mac works with Hello-only on. Steps: [experiments/a_lockscreen](experiments/a_lockscreen/README.md)

In a Windows 11 ARM virtual machine (Parallels, Blood's Intel/AMD version under emulation), a Blood program running as SYSTEM captured the clock page and the PIN page at 3600x2066, typed the PIN once and unlocked Windows.

Not proven by this test: the virtual machine uses a local account, and the Hello-only setting restricts only Microsoft accounts. The real PC answered that part later, and that capture works with its graphics card.

Learned for the server:

- The clock page is on the ordinary "Default" desktop. Only the sign-in page is on "Winlogon". Ask Windows whether the session is locked (`WTSSessionInfoEx`) instead of judging by the desktop.
- Capture has to follow the switch between those two desktops.
- Windows may offer the password or another option first, so the person needs working mouse input on the sign-in page to choose the PIN.
- The PC needs the 64-bit Visual C++ runtime, or Blood won't start.

### 1. Live picture
Windows screen in a Mac window, view only, with per-stage timings on screen.
**Done when** it runs for 30 minutes and meets the 13 ms target.

#### Milestone 1 status (24 December 2026)

**The live picture works from the virtual machine, using software encoding.** Code: [remote](remote/README.md). It's encrypted, reconnects by itself, and shows its timings in the title bar.

Milliseconds from Windows drawing a frame to the Mac having it drawn, on a moving test pattern. Runs of 6 to 14 seconds, no frames lost:

| Size sent | Middle | 99% of frames | Encoding alone | Frames per second |
|---|---|---|---|---|
| 1880x1080 | 15.1 | 34.7 | 12.1 | about 42 |
| 2508x1440 | 21.7 to 22.4 | 28.9 to 34.1 | 18.2 to 18.4 | about 44 |

- "Encoding" includes the color conversion on the GPU and copying the frame out of it. At 1440p everything else adds up to about 4 ms, so the encoder decides whether we reach 13 ms.
- The network figure relies on comparing two clocks, so it can be off by a millisecond or so. The virtual machine is also on the same Mac, so there's no real network in it.
- macOS still takes about 20 ms more to put a drawn frame on the display, as experiment C found.

**Graphics card encoding works on the real PC's Radeon RX 7900 XTX.** The PC has an AMD card and Intel graphics. The server asks Windows for the encoders of whichever one the main screen is plugged into, so one piece of code covers both, and frames stay in that card's memory. If it fails, the server says why and uses software encoding.

- The virtual machine has no such encoder, so there only the fallback runs for real. A throwaway build tested the rest by driving the software encoder with Windows' events and GPU textures: 150 of 150 frames came out, including after a deliberately late one.
- `server check` lists the PC's cards and encoders and times them, without the Mac.
- On the PC, at 2292x1440: middle 5.8 ms, 99% 8.4, worst 9.9. All 150 frames came out and none were held back. The screen was probably a Remote Desktop session (32 updates per second) and mostly still, so this needs repeating at the PC itself with things moving.
- Those frames averaged 114 KB, against 4 KB from the software encoder on the same screen. That may be padding to keep the bitrate steady, so the server now removes padding before sending, and `check` reports how much there was. Not confirmed on the card yet.

**First stream from the real PC** (Radeon encoder, the Mac on Wi-Fi, 90 seconds): the picture showed up, with 1608 frames shown and 3 lost.

| Milliseconds | Middle | 99% | Worst |
|---|---|---|---|
| Encoding | 6.0 | 7.6 | 8.8 |
| Network | 4.8 | 46.3 | 295.7 |
| Decoding | 1.7 | 2.3 | 3.3 |
| Drawing | 1.4 | 3.4 | 92.9 |
| **Total** | **14.1** | **55.5** | **308.7** |

- **The target isn't met yet** (13 ms, and 25 ms for 99%). It was set for a wired network. The Mac's Wi-Fi is the main cause: a ping to its own router took 2.8 to 64 ms just afterwards.
- It averaged about 18 frames per second, so this says nothing about 60. The PC may have been in a Remote Desktop session, or its screen partly still.
- 242 frames weren't timed because the viewer's window was hidden at the time.
- The one 93 ms drawing delay is unexplained.

**The Mac's Wi-Fi paused for about 75 ms every 0.52 seconds, and the cause is confirmed: AWDL**, Apple's direct link between devices, which takes the radio to another channel. Measured with small packets to the Mac's own router:

| | Link on | Link off |
|---|---|---|
| Middle | 3.2 ms | 2.8 ms |
| 99% | 70.3 ms | 5.2 ms |
| Worst | 75.2 ms | 8.6 ms |

- `sudo ifconfig awdl0 down` turns it off, and `up` turns it back on. AirDrop, Sidecar and similar stop working meanwhile, and macOS may turn it on again by itself.
- Closing iPhone Mirroring, sending more often and marking packets as urgent made no difference.
- Later, the viewer could offer to turn it off while streaming.

**Second stream from the real PC, with the link off:** total 13.8 ms in the middle, 34.2 for 99%, worst 37.5. But 67 frames were lost and the video looked jerky. Only 602 of 1233 frames were timed, as the window was hidden for part of the run. The PC was in a Remote Desktop session, which limits it to 32 updates per second.

**Lost packets are now sent again** instead of starting over with a complete picture. Big frames are also spread out, Windows gets a bigger send buffer, and macOS is told not to slow the viewer down while it's hidden. In the virtual machine, with packets thrown away on purpose (`viewer SECONDS LOST-PER-1000`), 8 seconds each:

| Thrown away | Frames given up | Frames saved | Middle | 99% |
|---|---|---|---|---|
| none | 0 | 0 | 15.7 to 16.1 | 46.7 to 63.1 |
| 2% | 0 | 67 to 76 | 20.4 to 20.5 | 41.6 to 44.3 |
| 10% | 0 | 222 | 26.6 | 48.5 |

**Third stream from the real PC** (new version, device link off, a video playing, 90 seconds): 5149 frames, about 57 per second. None were given up, and none of 461,912 packets were lost.

| Milliseconds | Middle | 99% | Worst |
|---|---|---|---|
| Encoding | 6.1 | 8.5 | 11.1 |
| Network | 6.9 | 12.1 | 40.2 |
| Decoding | 3.2 | 5.0 | 5.5 |
| Drawing | 1.6 | 3.2 | 5.2 |
| **Total** | **18.0** | **25.8** | **52.7** |

- 99% is now close to its 25 ms target, on Wi-Fi. The middle is above its 13 ms target.
- Frames were about 90 packets each, which makes roughly 45 Mbps when 30 was asked for. The screen was the one that reported 32 updates per second, so the encoder planned for 32 frames and made each one too big. The server now plans for at least 60. The fourth run below shows the effect.
- What lost 67 frames in the second run is still unknown, as that version didn't count packets.

**Fourth stream from the real PC** (planned for 60 frames per second, 90 seconds of video): 5270 frames, about 59 per second. None were given up and no packets were lost. Frames were about 42 packets each, less than half as big as before.

| Milliseconds | Middle | 99% | Worst |
|---|---|---|---|
| Encoding | 5.9 | 8.2 | 27.8 |
| Network | 5.5 | 9.0 | 18.2 |
| Decoding | 2.4 | 3.5 | 4.4 |
| Drawing | 1.6 | 3.8 | 4.5 |
| **Total** | **15.9** | **21.7** | **43.0** |

- **The 99% target (25 ms) is met, on Wi-Fi. The middle (13 ms) isn't.** Everything but the network adds up to about 10 ms, so a wired network should bring it under 13.

**The 30-minute run from the real PC**, on Wi-Fi with the device link off: 102,606 frames, about 57 per second, and none given up. 749 of 4.1 million packets were lost (0.02%), and 52 frames were completed after asking for pieces again.

| Milliseconds | Middle | 99% | Worst |
|---|---|---|---|
| Encoding | 5.9 | 7.9 | 11.6 |
| Network | 5.3 | 9.0 | 39.3 |
| Decoding | 2.3 | 3.6 | 7.6 |
| Drawing | 1.4 | 2.8 | 6.6 |
| **Total** | **15.0** | **20.9** | **49.1** |

- **It stays fast for 30 minutes.** The 99% target is met. The middle is 2 ms over its target, on Wi-Fi.
- **The viewer stopped once for about 1.1 seconds**, which the totals above leave out. macOS took that long to hand it a buffer to draw into. It couldn't receive while it waited, which may explain the lost packets, though the same pause in a local test lost none.
- **Fixed on the Mac side:** buffers are now fetched on another thread, so the viewer keeps receiving and decoding, and draws the newest frame as soon as it can. With fake 1.1-second pauses on the same clip, the old viewer stopped each time and the new one kept going. If macOS withholds a buffer, the picture still can't change until it arrives. The report now shows that as "picture held".
- The viewer's memory went from 97 to 103 MB, with a peak of 108. About 6 MB of that was the list of timings. Timings are now counted in a table of fixed size.
- 21% of frames weren't timed, because the window was hidden. The server's memory wasn't recorded.

**Lock and unlock on the real PC: passed.** While the PC was locked, video stopped for 33 seconds, then came back by itself on the same connection with nothing lost. It stopped again when the PC was locked a second time, and the PC was still locked when the viewer closed.

**Still to do:** a wired run, to confirm the 13 ms target.

### 2. Control
Keyboard, mouse, scrolling and the locally drawn cursor.
**Done when** you can work on the PC normally, and no key stays stuck after a dropped connection.

#### Milestone 2 status (24 December 2026)
**Done.** Tested in the Windows VM, then tried by the user on the real PC over Wi-Fi for about 3.5 minutes: everything worked.

- **Input:** 50 made-up Mac events (letters, Shift, Ctrl, Alt, arrows, keypad, repeats, left, right and middle clicks, a drag, scrolling both ways) reached a Windows program correctly, once each and in order. That also held with 20% of the viewer's input packets and 10% of the server's packets thrown away.
- **Delay:** the PC confirmed input after 11 ms (middle), including while the screen changed at 60 frames per second with the VM's software encoder. The server now listens for input while a frame is being encoded.
- **Nothing stuck:** held keys and buttons were let go after killing the viewer, closing it normally, and stopping the server with Ctrl+C. If the server itself is killed, it can't let go. It clears leftovers when it next starts.
- **Pointer:** the PC sends the pointer's picture when it changes, and the Mac draws it, so moving it has no network delay.
- **Choices:** Command is the Windows key, sent only once it's clear that macOS didn't keep the shortcut. The first click on the window isn't sent.
- **Known gaps:** programs running as administrator ignore input unless the server does too. When the PC moves its own pointer, the Mac's doesn't follow. On European Mac keyboards, the keys left of 1 and right of left Shift may be swapped.

**Timings from that run:** total 13.7 ms (middle), 20.0 (99%), 45.0 (worst). 7,583 frames, none given up, no packets missing at the end. Apple's device link was on at both checks, yet the longest network time was 20.2 ms, so the 75 ms pauses didn't show up this time. We don't know why.

**Not tried on the real PC:** killing the connection with keys held (tested in the VM only), and programs running as administrator.

### 3. Parsec feel
Loss recovery, automatic bitrate, smooth frame timing, 120 Hz, and relative mouse mode for games.
**Done when** it stays usable with 2% packet loss and 30 ms of network delay, and recovers from a bad moment within half a second.

**Built on 24 December 2026, tested in the VM.** Installed on the real PC the same day: 1920x1200, 13 to 14.5 ms in total, about 73 frames per second, nothing lost. Bad networks and Game Mode haven't come up there yet.

**Measured first,** on the real PC at 1920x1200 over Wi-Fi, for one minute: 13.8 ms in the middle, 15.2 ms in the slowest half-second, up to 121 frames per second, 2 to 24 Mbps. So the average was fine, and the work went into bad moments.

**Built:**
- Spare pieces when packets get lost, resends timed by the network's own delay, a bitrate that follows the network, and a pause of up to 150 ms to empty a queue.
- Game Mode for the mouse, on by default since 26 December 2026. 120 Hz was already there. Frame timing was left alone, because holding frames back to even them out would add delay.

**Tested** with a pretend network between the VM and the Mac, and a test picture of about 8 Mbps:

| Network | Before | Now |
|---|---|---|
| 2% loss, 30 ms each way: middle / slowest 1% | 58 / 126 ms | 47 / 54 ms |
| Same: frames shown per second | 24 | 45 |
| Drops to 4 Mbps for 4 seconds: worst delay | 523 ms | 208 ms |
| Same: until delays are back under 50 ms | not timed | 0.48 s |
| Nothing arrives for 0.4 seconds | not tested | back in about 0.1 s |
| Wi-Fi pauses of 60 ms | not tested | bitrate stays up |

- **Weak spots:** on a slow network the bitrate first drops further than needed, down to 6%, and takes a few seconds to climb back. With 2% loss, 30 ms and only 6 Mbps together, there was one gap of 0.6 seconds.
- **Not tested:** whether the Radeon's encoder changes its bitrate while it runs (the log says so if it refuses), and Game Mode with a real mouse and game. In the VM, its movements arrived exactly once with 5% loss.

**Smoothness, 27 December 2026. In progress.** The user finds Fortnite smoother in Parsec.

- **Measured on the Mac** with a test server sending exactly 60 or 120 pictures per second. At 120, nearly all appear at the right interval. At 60, runs varied from 0% to 41% of pictures one refresh (8 ms) early or late. That was in a window; full screen isn't measured.
- **Fixed on the PC, effect in a game not yet known:** the server now goes before games on the graphics card (highest priority, one lower on NVIDIA) and on the processor. Before, it had normal priority, so a busy card would hold up every picture. Repeats that sharpen a still picture wait 50 ms, not 16, so they don't get in a slow game's way. The VM can't imitate a busy Radeon, so there only the settings themselves were confirmed.
- **Tried and dropped:** holding pictures back to match the PC's rhythm, with `presentDrawable:atTime:`. No better at 60, and at 120 macOS dropped 92 to 144 of about 1200 pictures in 10 seconds.
- **Fortnite on the real PC, 25 minutes of timing.txt:** 82 pictures a second drawn, 88 sent, 67 shown. Encoding 4.7 ms and network 3.7 ms in the middle. About 1.3 gaps of around 83 ms every second (75 to 92), already there in the times at which the PC drew. Gaps over 100 ms aren't counted.
- **Compared in the VM:** with an animation that pauses 83 ms once a second, "sent" stays at or above "drawn". With our own loop stalled as long, it falls 8 a second below. In Fortnite it's 5 to 7 above, so real pauses in what Windows draws are likelier than a stall of ours. In the VM none of the loop's regular steps (mice, sound, clipboard, pointer) made such gaps. Its software encoder and virtual screen can't show how a busy Radeon behaves.
- **Found with `server.exe gaps NAME`,** which watches the screen independently of the stream (28 December 2026): in Fortnite the game drew evenly, with 1 pause in 50 seconds, while the Mac counted 14 to 16 pauses every 10 seconds. The Mac's Wi-Fi has them too, without Mesmer's video: up to 75 ms, every 0.5 seconds. That's Apple's device link again (see milestone 1), so not our capture.
- **The pause when entering the lodge** is probably Fortnite itself: 25 pauses of about 33 ms on the PC. The user sees it in Parsec too, finds Mesmer very playable, and will lower the game's settings.
- **Tried and not used:** sending only as many pictures as the Mac's screen can show (branch `even-rate`). A pretend game in the VM drew 175 a second for a 120 Hz screen:

| | Shown a second | Delay, middle | Delay, 99% |
|---|---|---|---|
| Good network, all sent | 120 | 9.2 ms | 13.4 ms |
| Good network, limited to 120 | 120 | 10.2 ms | 14.0 ms |
| Imitated Wi-Fi pauses, all sent | 103 | 9.2 ms | 13.8 ms |
| Imitated Wi-Fi pauses, limited to 120 | 101 | 10.1 ms | 17.7 ms |

  The delays leave out the wait for the screen. The Mac already shows the newest picture at each refresh, so extra ones do no harm and fill holes. The limit saved about a quarter of the packets. Whether a busy Radeon would gain from encoding less isn't known.
- **A limit in the game does help:** when the pretend game itself drew 120 a second, pictures were 0.4 ms off their rhythm in the middle, not 2.4.
- **Not explained:** in Fortnite the Mac showed about 90 a second of 150 sent. Pauses alone would leave about 103.

### 4. Hello and daily use
- Windows service that starts at boot and follows the screen between desktop, lock screen and admin prompts.
- One-time pairing: compare a code on both screens, then each side remembers the other's key.
- Touch ID on the Mac before connecting.

**Done when** you can reboot the PC, connect, type your PIN and work, with Hello-only on the whole time.

#### Milestone 4 status (24 December 2026)
**Done.** The user restarted the real PC, connected from the Mac with Touch ID, and signed in with the PIN through the viewer, with Hello-only on. The same had worked in the VM first.

- **Three parts:** a service, a SYSTEM part for the screen and input, and a network part under a limited account without privileges.
- **Restart:** the lock screen was on the Mac 12 seconds after the restart, with nobody signed in.
- **Switching:** the picture follows Windows between desktop, lock screen and sign-in page. Windows ignores Windows+L from a program, so the service locks the PC itself.
- **Recovery:** both the network part and the service came back within 5 seconds of being killed. With a wrong address, the PC found the Mac by name in 3 seconds.
- **Pairing and Touch ID:** the user confirmed that the 6-digit code matched and that Touch ID worked. The Mac's key is locked by its Secure Enclave, and opening it with Touch ID or the password works without a developer signature. It relies on one key attribute that Apple doesn't document.
- **Defender:** it removed the service at first (`Behavior:Win32/DefenseEvasion.A!ml`, its behavior model). The user allowed that warning in the VM. On the real PC it hadn't removed the service when last checked. An attempt to add an exclusion there failed for lack of permission, and whether it was added later isn't known.
- **Wide screen:** the real PC's screen is 7680x2160. At 5120x1440 the Radeon's H.264 encoder refused the format (code c00d36b4), so the processor encoded instead. The likely cause is a limit of 4096 pixels in width. `install 1080` sends 3840x1080. The log confirmed that the Radeon encodes that size, also after a restart.
- **RDP:** signing in through Mesmer takes the session over from Windows' own Remote Desktop. Windows allows one active session at a time.
- **Not confirmed:** Windows' dimmed admin prompts (an admin window was opened on the real PC, but not whether the prompt was answered from the Mac), fast user switching, and a sleeping screen.
- **VM snapshot:** "Before Blood service (milestone 4)".

#### Copy and paste, and the resolution menu (24 December 2026)
**Works in the VM and on the real PC.** Brought forward from milestone 6 at the user's request. On the real PC, the user confirmed that copying text works. "Match This Mac" gave 3200x1800, which is readable in full screen, with black bars above and below because the Mac's screen is taller.

- **Copied text** goes both ways, up to 1 MB, and also arrived whole with 10% of packets lost on the way to the Mac. Text marked as private stays on the PC, with all three marks tested. The Mac side checks for such marks too, but that wasn't tested.
- **A fourth part on the PC:** the clipboard is handled by a small program with the signed-in user's rights. Windows hides custom clipboard formats from SYSTEM, and those include the marks on private text.
- **Resolution:** the PC's own, matching the Mac, or a size. Windows is told that it's temporary. It went back when the viewer closed, and within a quarter of a second when the screen part was killed. It stayed in place on the lock screen.
- **Size limit:** pictures are at most 4096 wide, and smaller ones are tried if the graphics card refuses. The VM has no such card, so the retry hasn't run.
- **Fitting the Mac's full screen:** its area is 3600x2262, close to 16:10. The real PC has no 2560x1600, so that choice became 2560x1440, with bars. **Decided: the user keeps 1920x1200,** which is sharp enough and should leave about 6 pixels above and below. Not needed now: a custom 3024x1900 in AMD's software for an exact fit, or stretching or cropping in the Mac app.
- **Radeon:** it encodes 3200x1800 and 3840x2160. At 1920x1200 over Wi-Fi, three looks at the title bar showed 12 to 16 ms in total and up to 119 frames per second.
- **Fixed with milestone 3:** the title bar says when the PC doesn't have the size that was picked, and the log has every switch.
- **Not tested:** macOS's permission question about pasting, pasting text that was held while the PC was locked, and long text from the Mac since the clipboard moved to its own program.

#### Fitting windows, and the zoom (24 December 2026)
**Works on the real PC,** where it moved 3 windows and the user saw all of them in view. Switching the zoom works there too (29 December). Not confirmed there: the own zoom coming back after leaving, because the user reconnected quickly, and windows going back afterwards. The user lost windows off the screen when connecting, and some were too large.

- **What it does:** see "Windows that don't fit" in the [README](remote/README.md). A small SYSTEM program on the ordinary desktop does the work, because ordinary programs can't move an administrator's windows.
- **Tested** with seven windows on 3600x2066, shown at 1680x1050: at the right edge, too large, of a fixed size, minimized, maximized, and one whose program hangs. All ended up in view, and all went back exactly, also after the screen part was killed.
- **Zoom:** 125% and 150% worked, and the PC's own 200% came back, also after the kill. It's written down in percent before the resolution changes, because Windows counts in steps that depend on the resolution, and forgets the zoom when that changes. It's in a file too, for after a power cut, which wasn't tested.
- **Fixed, the wrong zoom after coming back at once (29 December 2026):** the server asks Windows for the PC's own zoom whenever a viewer comes. If one came back within about 3.5 seconds and putting things back was slow, the resolution had already changed again, and it could take another zoom for the PC's own. Now it keeps the one it knew. Tested in the VM with an imitated zoom: the old code left the wrong one in 2 of 5 cases, the new code in none, and a zoom changed on the PC while nobody was connected still counts. It's not known whether this happened on the real PC.
- **Custom zoom:** Windows can't be told to go back to one, so then the zoom is left alone. The VM has one, so the zoom tests used a throwaway build that first set an ordinary 200%.
- **Not tested:** several screens, windows of an administrator, and connecting while the PC is locked.

**Fixed: a restart when the server started.** The real PC's log had "A helper ended ... Starting both again" at 18:40:42. The network part gave up if it looked at the pipe before the screen part had opened it. With a screen part slowed down on purpose, the old code restarted forever and the new code started once. That this was the cause on the real PC is likely, not certain, because the old log didn't say why. The log now has the reason.

**Fixed: one refusal and the resolution stayed.** At 19:08:42 the real PC's Windows refused to switch to 1920x1200 (code ffffffff, a general failure), and the server didn't try again. It now tries up to 10 times, and every other time lets Windows choose the refresh rate. With 5 refusals forced in the VM, the 6th try worked. Why Windows refused isn't known.

**Windows with the wrong scaling, cause not found.** On the real PC, some windows need to be minimized or maximized a few times before their scaling is right. The VM never showed it. As a best guess, the server now makes each window one pixel smaller and back, about 2 seconds after connecting and after disconnecting, so that programs lay themselves out again. Whether that helps, only the real PC can tell.

**Magnifying in the viewer (0.9.0, 29 December 2026).** Built on the Mac's side only. **Works on the real PC,** as the user confirmed.

- **How:** the window's layer shows a section of the picture (`contentsRect`), so nothing is drawn or sent differently. The section sits in the picture as the mouse sits in the window. So the place under the mouse is the same with and without magnifying, and clicks need no conversion.
- **Tested on the Mac with a still picture:** the right section shows at 2.25 and 3 times, also with black bars beside it. The mouse positions for the PC are right, and the shortcuts work. The PC sees Ctrl and Alt go down and up, because they come before the key that makes it a shortcut, but not the key itself.
- **Fixed along the way:** letting go of Command last after one of Mesmer's own shortcuts looked like a tap of the Windows key, which opens the Start menu. Control-Option-Command-G had this too.
- **Not measured:** the delay while magnified. **Not confirmed one by one:** each gesture, scrolling with the keys held, full screen, and games.

**Still open:** a fuller settings menu (bitrate, pairing, timings), and HEVC for the full 7680x2160.

### 4b. Copy and paste files
Asked for by the user on 24 December 2026. **Works on the real PC in both directions,** as the user confirmed. Not confirmed there: whether a video stays smooth meanwhile.

- Copy files on one computer and paste them on the other, both ways.
- Files get their own transfer path that gives way to the picture, with progress and a way to cancel.
- **How it works:** see "Files" in the [README](remote/README.md). Folders count, and there's no size limit, only one of 5,000 files. On the PC, files are fetched when someone pastes. On the Mac they're fetched first, because Finder wants finished files.
- **Safety:** the PC's programs that touch files run with the signed-in person's rights. Names from the other side can't point outside the folder.
- **Giving way to the picture:** the receiving side asks for pieces, and asks for fewer as soon as they take 15 ms longer than usual. The PC reads ahead, and says how long a piece waited there, so that this doesn't look like a slow network.
- **Progress:** a box in the window, as the user asked, because the title bar can't be seen in full screen.

| 60 or 150 MB, all with matching hashes | Speed |
|---|---|
| PC to Mac, no limit | 60 to 68 MB/s, 30 with a moving picture |
| PC to Mac, 200 Mbps with 1% loss, moving picture | 21 MB/s |
| Mac to PC, 60 Mbps with 1% loss | 5 MB/s |

- **The picture meanwhile:** about 60 frames per second instead of 110, and 15 to 25 ms later. The VM's processor also does the encoding, so the real PC may do better.
- **Also tested:** cancelling on the Mac, the viewer closing during a paste, updating the server while an old part still runs, and the same text copied again after files.
- **Tested differently from real use:** the VM was locked, so the programs ran in a session of Windows' services, as SYSTEM. Copying as the signed-in person in the real Explorer, cancelling there, and a real video playing meanwhile remain for the real PC.

**Done when** a large file can be copied each way while a video keeps playing smoothly.

### 4c. Sound
Asked for by the user on 24 December 2026. **Built, tested in the VM, and installed on the real PC,** where the user said it "sounds good". Which of the points below that covers isn't known.

- **PC to Mac only,** no microphone, with a menu to turn it off or to silence the PC's speakers.
- **How it works:** a small program with the signed-in person's rights records what Windows plays (loopback, no driver), and hands it straight to the network part, so it never waits for a picture. It's uncompressed 48 kHz stereo in pieces of 2.5 ms. Each packet also has a copy of the piece two before.
- **On the Mac:** the player keeps as much in reserve as the longest wait of the last 20 to 40 seconds needs, and plays up to 0.4% faster or slower to stay there. Lost pieces are covered by the one before, fading out.

| Test tone, from the PC to the Mac's output | Delay | Gaps |
|---|---|---|
| Virtual network | 50 ms | None |
| Pauses of 35 ms every 0.7 s, 1% loss | 66 ms | 1 piece of 6,100 |
| 150 MB file copying meanwhile, no limit | not measured | None |
| The same with 40 Mbps and 1% loss | not measured | None |

- **Also tested:** the helper being killed (back within 0.1 s), speakers left silent by a crash, speakers that were muted before, both menu items while connected, and 12 s of silence.
- **The VM's own sound card** runs up to 10% slow for 2 seconds after resting, which made short gaps there. With an exact clock there were none.
- **For the real PC:** whether silencing the speakers leaves the recording alone, how it sounds with a video, Bluetooth headphones, and switching outputs on the PC. In the VM, Windows' sound output stopped working after its audio service was restarted, so coming back from that wasn't seen.

**Done when** a video on the real PC plays with sound that matches the picture.

### 5. RDP mode
Lets existing RDP apps connect, including on phones and other PCs. It reuses the same capture, H.264 encoder, input and service.
- Uses its own password, never the Windows one.
- Network Level Authentication isn't needed for the two apps tested, which saves writing NTLM.

#### Which apps accept Blood's TLS (26 December 2026)
Checked with [experiment D](experiments/d_rdp/README.md), which goes as far as the app's login message. Nothing else of RDP mode is built.

| App | By name | By IP address |
|---|---|---|
| Windows App 11.4.5 on the Mac | **Works** | Fails with Blood's TLS as it is |
| Windows' own Remote Desktop, Windows 11 | Not tried | **Works** |
| Windows App on phones, other apps | Not tested | Not tested |

- **Both agree to skip Windows' own login** and send their login inside the encryption instead. Windows' app included a saved password. Windows App sent only a user name, because none was saved. So RDP mode needs its own sign-in page.
- **The address problem:** Windows App sends a bare address as the server's name. The TLS standard forbids that, and Blood refuses it. A copy of Blood's TLS that ignores it accepts such a connection, tested with OpenSSL but not yet with Windows App.
- **Certificates:** RSA and P-256 both work in Windows' app, which warns once about a self-made one. Windows App was only tested with RSA.
- **RDP details learned:** the conference answer must repeat exactly which logins the app offered (else error 0x609), and the app's number must not equal one of its channels.

**To decide before building:**
1. **Whose TLS.** Blood's says about itself "early pre-alpha and unaudited, do not use it in production", and would need our own patched copy. Windows' own (Schannel), called from Blood like the rest of Windows, is well tested and also does TLS 1.2 for older apps. Recommended: Windows' own. Not tried yet.
2. **An open port.** RDP apps connect to the PC, so Windows' firewall needs an opening. Today the PC calls the Mac and nothing is open. RDP mode should be off at first, and only reachable from the local network.

**Done when** the RDP app on this Mac can connect, show the screen and control the PC, with Hello-only on.

### 6. Extras
Multiple monitors, AV1 and sharper color. Standard H.264 video softens colored text, which matters more for desktop work than for games.

**Decoding with angiogram. Built and measured on the Mac on 28 December 2026. Works with the real PC since the same day.**

[angiogram](https://github.com/sithtoast/angiogram) 0.3.1 replaces our own calls to VideoToolbox. It hands over the same pictures without copying them, in plain color and in HDR.

- **Tried with the real PC:** HDR, plain color and changing the resolution all work.
- **Same pictures:** 3,000 frames in five clips came out identical, with the same notes about their colors, also for HDR video that doesn't mention its colors.
- **As fast, within what can be measured.** Milliseconds per frame at 120 a second on the M5 Pro, with both decoders getting the same 599 frames in turns:

| Clip | Middle, old | angiogram | 99%, old | angiogram | Worst, old | angiogram |
|---|---|---|---|---|---|---|
| HDR, 4K, 30 Mbps | 2.61 | 2.67 | 3.56 | 3.30 | 4.17 | 3.73 |
| Plain, 4K, 30 Mbps | 2.55 | 2.57 | 3.17 | 3.44 | 20.71 | 21.43 |
| HDR, 1440p, 60 Mbps | 1.98 | 2.00 | 2.86 | 2.99 | 7.10 | 7.24 |
| Plain, 1440p, 60 Mbps | 2.52 | 2.59 | 4.55 | 3.72 | 23.82 | 22.69 |

- **The worst ones** in plain color are the frames right after the first, with both decoders.
- **Plain 4K may be about 0.1 ms slower.** Each decoder by itself, in 14 rounds each, took 2.74 and 2.84 ms on average, while single rounds differed by 0.6 ms. angiogram doesn't ask macOS for real-time decoding, as our code did. Asking for it made no lasting difference.
- **What's lost:** when macOS can't decode a frame, the message no longer has macOS's number for why.

**Pictures on the clipboard. Built and tested in the VM on 26 December 2026. Pasting works on the real PC, as the user confirmed on 29 December.**

- **How it works:** a picture travels as a PNG over the same path as copied files, with a mark. The PC gets it when a program asks for it, the Mac right away. Windows' and macOS's own imaging libraries convert it, called from Blood.
- **Checked pixel by pixel, both ways:** no difference, also with see-through parts on white and at 5120x1440. Pictures in the Mac screen's colors are converted to ordinary ones: 9 of 10 values are within 2 of 255 of what macOS makes of them.
- **Speed in the VM:** a 5120x2880 photo (17 MB) takes 1.2 s to paste, and a 5120x1440 drawing (1.5 MB) reaches the Mac in about half a second. The live picture was as smooth as without copying.
- **Also tested:** private copies stay put, cells arrive as text, a newer copy wins while a large picture is still being converted, and pictures aren't sent back to where they came from.
- **Not tested:** real programs such as Paint, Word or Snipping Tool, because the VM was locked. The test used Windows' own clipboard functions under the system account.

**Done when** a screenshot can be pasted from either computer to the other on the real PC.

**Several addresses for the Mac. Built and tested in the VM on 26 December 2026. The real PC connects with it at home. Not yet tried over Tailscale itself.**

- **How it works:** the PC still calls the Mac, so nothing opens in Windows' firewall. It calls up to 8 addresses in turn, 150 to 500 ms apart, and uses the first that answers. Both sides remember several calls, so a slow way and a fast one don't get mixed up.
- **Setting them:** `server.exe pair` takes several, and `server.exe addresses` shows or changes them later. A pairing from before still works, and an older server can read the new file.
- **Time to connect in the VM:** 0.2 to 0.5 s, also with a dead address first and away from home, where the Mac's name can't be found. Looking up a name used to hold up everything for almost 3 seconds, so that now happens in the background.
- **Also tested,** with a pretend second route: a round trip of 800 ms, a slow way listed before a fast one, and losing the way in use. It noticed after 5 seconds and was back on the other one right away.
- **Packets** are at most about 1,170 bytes, which fits Tailscale's limit of 1,280.

**Done when** the real PC connects at home and over Tailscale without changing anything in between.

**From bloodamp,** the user's own player with decoders in Blood: its Opus decoder could save about 3 Mbps of sound on slow networks, once there's an Opus encoder for the PC too. Its video decoders can check our streams independently.

**Mouse in games. Works in Fortnite on the real PC since 27 December 2026, with a mouse of our own.** Before, the mouse worked in menus but not on things in the scene. Game Mode existed but was off unless turned on by hand.

- **Turning on Game Mode didn't help there,** because the user was in the Winterfest lodge, where the pointer shows and presents are clicked in the 3D scene. Watching it on the Mac showed the following.
- **The pointer flickered between the PC's and the Mac's:** every new title, twice a second, made macOS bring back its arrow. Now macOS doesn't choose the pointer over the picture, and ours is put back if it still changes. Not yet seen working on the Mac.
- **Clicks came with moves:** the PC moved the pointer to the click's place on every press and release, even when it was there already. After the first fix it only did so if the pointer was elsewhere (changed again on 27 December, see below). In the VM, a game saw 1 or 2 moves during each click before, and 0 in all 14 after. That wasn't why the presents didn't respond.
- **Presents in the lodge didn't open.** With Parsec they did, so it isn't anti-cheat. Restarting Fortnite while connected didn't help, so window handling stays as it is. `server.exe mouse NAME` records what games get from the mouse, to compare a click from Parsec with one of ours. It reads in steps of up to 16 ms, so its times are that exact.
- **What the recordings showed (27 December):** the same places in the game's window were clicked, with the same window in front, no modifier keys held and no controller. Three things differed. Parsec moved the pointer at most 16 ms before each of 9 presses, while our last move was 1.5 to 5 seconds before each of 6. Parsec's places are marked as across all screens (`VIRTUALDESK`), ours were across the main screen. And with Parsec the PC was at 3840x2160, with us at 1920x1200.
- **Changed because of that, but presents still didn't open:** a move right before every press and none on release, places across all screens, and the last place repeated every 15 ms for 5 seconds after it stops. Repeating pauses while a button is down, and ends when something else moves the pointer. In the VM the recorder shows 14 of 14 clicks like Parsec's. The repeating hasn't shown a benefit, so drop it if the next recording doesn't speak for it.
- **Both connected at once (27 December):** with Parsec open, our clicks work and things in the lodge light up under the pointer. Once Parsec leaves, they don't. So what we send is fine, and Parsec changes something on the PC. Its last move before a click was always within 15 ms, but it doesn't repeat a resting place, so ours no longer does either.
- **Cause (27 December):** without Parsec, the PC has no mouse that Unreal counts. `server.exe devices` showed Parsec's own mouse (`VID_BEEF`, which never moves) disappear when it disconnected, and the count go from 1 to 0. The other 13 are entries that Windows can't name, probably left by Remote Desktop. `UGameViewportClient::GetMousePosition` gives nothing while `IsMouseAttached()` is false, and things in a scene need it, but menus don't.
- **Proven on the real PC (27 December):** the user's mouse is connected through the monitor's USB hub. With the monitor turned on, clicks from Mesmer work in Fortnite. So the fix is a mouse or receiver that stays connected while the monitor is off, such as one plugged straight into the PC. The driver below does the same without any mouse attached.
- **Our own driver works on the real PC (27 December):** Windows accepted it without test mode, the count went from 2 to 3, and the user reports that it works in Fortnite. Now built into the server as an option (`remote/mouse`, `server/driver.blood`, `server/still.blood`, `core/sign.blood`):
  - `server.exe mouse on` and `mouse off`. All in Blood, no PowerShell. The certificate's secret key only exists in memory.
  - The mouse is there while a viewer is connected and no other mouse counts. Looks once a second and takes well under a millisecond.
  - Tested in the VM: the signed catalog matches Windows' own byte for byte, a refusal is undone, and the mouse comes and goes with the viewer. ARM Windows refuses the driver, so only the real PC could show `mouse on` succeeding. It does there, as the user confirmed.
- **Switch on the Mac (27 December):** **Mouse > Give Games a Mouse if the PC Has None**. Tested in the VM: off took the mouse away within a second, on brought it back. It doesn't install the driver. If that's missing, or the server is too old, it says so.
- **Without any mouse attached, looked up on 27 December, nothing installed:**
  - **libvirtualhid (LizardByte):** user-mode driver with a mouse that Raw Input sees, properly signed, x64 only. Needs a paid license ($14.99 a year or $49.99 once) that is checked online about every 24 hours. The driver isn't open source, may not be passed on, and may not be used in competing products. So don't build it into Mesmer and don't copy its code.
  - **HIDMaestro (MIT):** signs its user-mode driver on the PC itself, as ours would. Its source says that this installed on x64 builds 19044 and 26100 without test mode, and that ARM64 always refuses it. That fits our VM result and makes it likely that the real PC accepts ours.
  - Neither gets around anti-cheat, and neither will we.
- **A mouse of our own:** a HID minidriver that runs in user mode, below Microsoft's `MsHidUmdf.sys`. No kernel code of ours. It has to be signed, so the PC must be told to trust a certificate. The secret key would be made on the PC, used once and deleted. **Tried on 27 December** (`experiments/e_mouse_driver`): written in Blood, and the x64 version does everything right against a stand-in for Windows' framework. ARM Windows in the VM refuses the certificate. By other developers' reports x64 accepts it, but that's not confirmed. With the VM in test mode for a moment, the ARM version ran in Windows itself: the mouse appeared, counted for Unreal games, and went away with its program. The real PC accepts it too, see above. It changes a security setting, so only with the user's yes.
- **Not chosen:** asking Parsec's installed driver for its mouse. The way to do it is undocumented and could break with any Parsec update.

- **Now:** it's on from the start, ignores a pointer that flashes up for less than 50 ms, hides the Mac's pointer completely, and says once how to get the mouse back. Only the Mac app changed.
- **Tested** with a stand-in game that hides and recenters its pointer and reads raw movement. With Game Mode off it got no movement at all, only positions. With it on, 1440 of 1440 units arrived, and clicks landed where they should.
- **Solved, lost input after a quick restart:** the PC sometimes got no input for the whole connection while the picture was fine. The connection wasn't at fault: in 63 quick reconnects every key and move arrived. When one Mesmer had just closed, macOS gave the keyboard to the app behind it a moment after the new one got it (2 of 38 restarts), and only a click brought it back. Mesmer now asks for it back once in its first 2 seconds, unless someone clicked elsewhere.
- **Unknown:** whether Fortnite's anti-cheat accepts movement from us.

**Game controllers. Built and tested in the VM on 26 December 2026. Not yet tried with a real controller, a game, or the real PC.**

- **How it works:** the Mac reads the controller (Xbox, DualSense, Edge and others) through Apple's GameController library, and sends its state with the last few changes in every packet. The PC shows games an Xbox controller made by Windows' own `InputInjector`, so no driver is needed. The USB connection itself isn't forwarded.
- **Tested end to end in the VM** with a stand-in controller on the Mac: all 14 buttons, both sticks and both triggers arrived once and in order. In the PC part's own test, each press took under a millisecond from there to XInput.
- **Nothing stays pressed:** when the viewer was killed with a stick held, the PC let go after half a second. When the program that holds the controller was killed, the controller was gone within 0.3 seconds.
- **Who gets the presses:** XInput gives them to any program while the PC is unlocked. Windows.Gaming.Input gives them only to the program in front.
- **Rights:** a controller made by an ordinary or even an administrator's program isn't seen by games. It has to be SYSTEM in the session at the screen, so a small program started by the screen part does it. That's also why the self-test is in the Mac's menu and not a command on the PC.
- **A limit of the VM:** it's an ARM Windows, and its injector can't be used by our x64 program in emulation. So there, the controller part was an ARM build of the same source. On an x64 PC the x64 build should work, but that hasn't been seen yet.
- **Left out:** rumble (the injector has no way back), adaptive triggers, motion, the touchpad, extra back buttons, several controllers, and forwarding any USB device, such as drives or webcams.
- **Button pictures:** games choose them from the controller that Windows reports, and that's always an Xbox one here. The viewer's own notice uses the PlayStation's shapes.
- **If it fails on the real PC:** the ViGEmBus driver works with most games and has rumble, but it's a third-party driver that is no longer developed, and not Blood. Using it is the user's decision. A kernel driver of our own isn't realistic, because Windows only loads those signed by Microsoft. One that runs in user mode may be possible, see "Mouse in games".

**Done when** a controller plugged into the Mac plays a game on the real PC.

**Unlock with Touch ID (0.10.0, optional, off by default). Built on 29 December 2026. It works in the VM and on the real PC: the user saved the PIN, touched the sensor, and Windows unlocked.** The Mac keeps the Hello PIN and has the PC type it after you approve with Touch ID. Without it, you type the PIN on the PC's lock screen as usual.

- **What it costs:** this Mac could then unlock the PC by itself. The window that asks for the PIN says so.
- **Where the PIN is:** in a file of its own, encrypted to a key in the Secure Enclave, like the pairing keys. It only opens for the fingers that Touch ID knew when it was saved, not for the Mac's password. The plan said Keychain, but as far as I know that protection needs a signed app there.
- **When it's sent:** only while the PC says that the PIN box has the keyboard. If the clock is showing, the Mac presses Escape first. The finger comes before the sending, and the PC is asked again after it.
- **One attempt per approval.** Each has a random number, and the PC types a number once at most. If Windows says no, the Mac deletes the PIN. If it isn't clear how it went, the PIN stays and nothing is repeated.
- Turning it off or forgetting the PC deletes the PIN. The PC never stores it, and neither side logs it.
- **A lock in the control strip,** as the user asked. It's yellow while the PC is locked and its PIN is saved, and then one click is enough. Otherwise it opens a menu like the other icons. The user unlocked the real PC with it.

How the PC does it (`server/asking.blood` looks, `server/unlock.blood` types):

- **Finding the box:** Windows tells screen readers what has the keyboard. The PIN box is a password field named "PIN", number 5 on its page, in `System32\LogonUI.exe`, on the protected sign-in desktop. All of that has to match, or the answer is no. A Windows that changes any of it turns the feature off rather than fooling it.
- **A program of its own,** on the sign-in desktop. Started on the ordinary one, it never sees the box. It only runs while the PC is locked and the Mac has a PIN for it.
- **Before every key** it looks again. A look takes a few milliseconds, 73 at worst.
- **The box is always emptied first.** Windows shows a "Show Password" button when the box holds something, but not after the keyboard was elsewhere in between, so the button alone isn't enough.
- **Return is only pressed if something is in the box.** A box for digits drops letters, and an empty one makes Windows object just as it does to a wrong PIN.

**Checked in the VM:** every place the keyboard can be on the sign-in page, a PIN that Windows rejects (a single 0, too short to be a real one), leftovers in the box, the box losing the keyboard, 30% of packets lost (3 of 3 passed on exactly once), and 5 connections in a row to a locked PC. That last one found a mistake: after three, the PC stopped watching.

**Not checked yet:** a finger that Touch ID refuses, fingers added after the PIN was saved, an admin prompt on the protected desktop, the page after a restart, several accounts, and Windows in another language.

#### A Linux server (begun 29 December 2026)

The user's PC runs Fedora with GNOME on Wayland, first from a live system and by 30 December 2026 installed. It has a Radeon RX 7900 XTX with the monitor on it, and Intel graphics. On the branch `linux-server`.

- **Picture:** straight from the graphics driver, as administrator, so it also covers the lock screen. The [test](experiments/f_linux_screen/README.md) worked on the PC: about half a millisecond to take a picture and convert it on the card.
- **Video:** AV1, because Fedora's drivers leave out encoding H.264 and HEVC. Angiogram does it through VA-API, and the picture never leaves the card. The Mac app decodes AV1 on its video chip, which takes an M3 or later. A bit in each frame says that it's AV1.
- **Angiogram 0.7.0** has all of this. Since 30 December 2026 both sides use 0.8.0, which also decodes H.264 and HEVC on AMD's and Intel's cards.
- **How many bits:** up to 30 Mbps, as on Windows, for screens of up to 3840x1080. Larger ones get more, but not in step with their dots: 50 Mbps for 3840x2160, and 80 for 7680x2160, which is the most. The network still decides how much of it is used.
- **AMD makes AV1 a bit too large:** 3840x1080 comes out with 1082 rows. The Mac cuts off what's too much at the bottom.
- **Which picture is on the screen** is asked every millisecond. The kernel uses the numbers of its pictures again, so each one's file stays open, and its own mark tells it from others. Only main layers count: the pointer has a layer of its own.
- **A dark monitor** gives the viewer a picture of a single color, so a key or a move can still wake the PC.
- **Keyboard and mouse:** devices of our own from the kernel's uinput. One mouse goes to places and another moves by distances, for games. No driver to install.
- **Four parts.** The one that reads the network gives up every right first: it runs as a user that owns nothing, in an empty folder, and can't get anything back. The one with the keyboard and mouse does the same once it has made them, as a user of its own. The one that sees the screen and the one with the resolution never touch the network. If one ends, all do.
- **Keys and clicks wait for nothing.** At first the part with the screen also pressed the keys, so they waited while a picture was encoded. With stand-ins for the card and the Mac, 10 to 11 ms for a new picture of 7680x2160, and a mouse move every 11 ms: a move took 2.5 ms in the middle and 12.7 at worst. Now it's 0.6 and 1.5. The network part also goes on listening while it sends a large picture.
- **On the real PC (30 December 2026, build 36):** the picture shows up, sharp and in the right colors. Typing works, and so does the lock screen. At 7680x2160 the Mac showed 26 pictures a second of 35, with 37.5 ms of delay in all. Encoding took 24.6 ms of that, though the same card needed 10.5 in angiogram's own test. Nothing was lost on the way. Text is tiny, as the whole wide screen is shown.
- **Encoding was slow because the card saves power** (measured with build 37 and `mesmer run stats`, 30 December 2026). At 3200x1800 with 60 pictures a second, its video part ran at 812 of 2934 MHz and took 12.8 ms. At 7680x2160 with about 85, it ran at 2300 MHz and took 8.6 ms. The 24.6 ms from build 36 fit 812 MHz too.
- **The video part stays fast while a viewer is connected (build 38),** agreed with the user. `linux/speed.blood` sets the card to "manual" and picks the highest video clocks. Graphics and memory go on saving power. A small process, the keeper, goes back to "auto" on a goodbye, a lost viewer, Ctrl+C, or when all the others are killed. If it's killed too, the next start goes back, and so does a restart of the PC. Any other setting than "auto" is left alone. Tested with a stand-in for the card's files, not yet on the real card.
- **Bits follow the pictures that really come (build 38).** The encoder divides the bitrate by the monitor's rate. At 240 Hz with 81 pictures a second, only 26 of 80 Mbps were used. Faster pictures count within seven of them, slower ones after a second, and fewer than 60 count as 60.
- **The Mac showed 42 or 43 pictures a second** of 60 and 81. In Low Power Mode macOS draws at most 60, and then pictures that arrive unevenly take each other's place. Repeated on the Mac with a test server: even arrival gives 58 at both rates, uneven arrival 48 at both. The MacBook was in Low Power Mode when this was checked, so probably also before.
- **A finished picture waits for the display,** which "Total delay" leaves out: 37 to 52 ms at 60 Hz. With `displaySyncEnabled` off, that's 21 to 25 ms, and there's no wait for a buffer. But more pictures are uneven by over 4 ms: 37 to 54% instead of 4 to 12%. Not measured at 120 Hz or in full screen. Not built in, as it's a choice between delay and smoothness for the user.
- **Builds 37 and 38 never found the card's own count of its work,** as they looked for the kernel's files under a wrong name. Fixed in build 39, so `run stats` and "Convert" in Stats for Nerds should have real numbers. The test had hidden it, as its stand-in answered to any name. It's strict now.
- **Resolution (build 37):** GNOME changes it, over the desktop's message bus (`org.gnome.Mutter.DisplayConfig`), written here in Blood without a library. It only listens to the user at the screen, so a helper becomes that user. The change is a "temporary" one: GNOME asks nothing and never stores it, so logging in again brings back the PC's own. The scale is chosen so that things stay about as large on the monitor. Other monitors move along. Settings such as HDR are said again, or GNOME would drop them.
- **Going back:** when the viewer closes, 10 seconds after it's lost, and also when all parts are killed by force, as the helper notices that and goes back before it ends. If someone changed the resolution on the PC meanwhile, it stays.
- **Checked:** against a real bus on the Mac, with a stand-in for GNOME that uses its own interface file and GLib. Then all together in the container, also with nobody logged in at first. Not checked: GNOME itself. Other desktops, such as KDE, get a message that it can't be done.
- **Copy and paste (build 40), both ways:** text, pictures and files. On Wayland a program without a window can't reach the clipboard, but GNOME gives it to its own remote desktop over the message bus (`org.gnome.Mutter.RemoteDesktop`), and to any program of the user at the screen. A helper becomes that user and uses only that part. It's in `linux/clip.blood`. It's the same in GNOME 49, 50 and 51, by their source code. GNOME calls it private, so a later version may change it.
- **When things travel:** text at once. A picture from the Mac at once too, as GNOME fetches it to keep a copy. Files from the Mac when a program here pastes them, into `~/.cache/mesmer`, which only that user can look into and which is emptied when the next viewer connects. If the paste is cancelled, the copying stops. What had been copied before the viewer came isn't shared.
- **What stays here:** anything a password manager marks as private, and everything while the PC is locked, as GNOME closes the session then. What the Mac copies meanwhile is there after unlocking.
- **Limits:** only GNOME. Pictures only as PNG, which GNOME's programs, Firefox and Chrome offer. Programs from Flatpak may not be able to open pasted files, as they can't see that folder.
- **Checked** in the container with stand-ins for GNOME, the programs and the Mac: contents byte by byte, also with 5% of the packets lost both ways, 80 MB, folders and odd names, a program that leaves early or never answers, locking, switching off, a Mac that stops answering, and the helper killed. GLib read every message we sent. Not checked: GNOME itself.
- **Built in `remote/linux`:** pairing, the connection, the screen, keyboard and mouse. The bitrate follows the network, with spare pieces against loss, as on Windows.
- **Checked on the Mac,** in a container with a real Linux kernel and a stand-in for the viewer: pairing, every kind of event as the kernel hands it on, letting go when the network goes silent or the viewer closes, connecting again, and that all parts end together, whichever ends first.
- **The picture was checked there too,** with a stand-in for the graphics card and angiogram's stand-in driver: motion, a picture that stays, a number used again, a dark monitor, another resolution, and an encoder that fails. No packets or open files were lost. The Mac's own chip decoded all 138 pictures that arrived. Later also at 7680x2160, with 60 of 60 pictures a second. Not checked: the real card in this program, GNOME, and the real viewer's window.
- **Not there yet:** HDR, the pointer's picture (the Mac shows its own arrow), looking the Mac up by its name, starting with the PC, sound, and Windows' zoom and window choices. Some code is the same as in the Windows server and should move to `core` once this works.
- **Before a release** it has to be linked with Debian's or Fedora's own startup files. The test builds now use Debian's.

#### A Mac server (idea, 30 December 2026)

Asked for by the user, for after the Linux server's clipboard. Nothing is built.

- **Already there:** the connection, the rules for input, copying and files, and encoding with the Mac's own chip in angiogram. Macs can't encode AV1, so it's HEVC, with H.264 for viewers that can't decode that. The viewer takes HEVC only for HDR so far, so HEVC in plain color needs an addition in `core` and the viewer.
- **HEVC is faster than H.264 on the Mac's chip** (M5 Pro, simple made-up pictures, 30 December 2026): 9.9 instead of 12.6 ms at 3024x1964, and 13.2 instead of 17.0 at 3840x2160. With 10 bits it's about the same as with 8. That's macOS's normal way. Its way for low delay was slower.
- **Missing:** capturing the screen (ScreenCaptureKit, which wants a kind of callback not used from Blood yet), encoding pictures that are on the graphics chip already and with 10 bits, mouse and keyboard, sound, permissions, and starting by itself.
- **After a restart** the disk is locked if FileVault is on, and no program of ours can run. Since macOS 26, a login over SSH with the password unlocks it (`man apple_ssh_and_filevault`), if Remote Login is on. That's the user's tip. It doesn't sign in to the desktop, so the sign-in screen still has to be shown and typed into.
- **The lock and sign-in screens** are the uncertain part. Developers report empty pictures and ignored input there, depending on the version of macOS.
- **Order:** a small test of capture, encoding and input; a server for someone who's signed in; sound, copying and HDR; then the sign-in screen as an experiment of its own.
- **To see it from the Linux PC,** a chat there builds a Linux client at the same time. [LINUX-CLIENT.md](LINUX-CLIENT.md) says who does what.
- **What the two need from each other:** the Linux client decodes HEVC on the card with angiogram 0.8.0 and RPM Fusion's drivers. The pictures come through the computer's memory so far.

#### A Linux client (begun 30 December 2026)

On the branch `linux-client`, in `remote/linux-viewer`. [LINUX-CLIENT.md](LINUX-CLIENT.md) has the order of work. So far there's a program without a window. It pairs, receives, decodes on the graphics card and counts.

- **It only watches.** The stand-in for a server lists every kind of message it gets: signs of life, requests for a complete picture or lost pieces, reports about the network, the question about the version, and goodbye. No keys, mouse, clipboard or resolution.
- **RPM Fusion's drivers are on the PC already,** so H.264 and HEVC work on the card too, HEVC with 10 bits.
- **The card with the monitor decodes.** By itself, angiogram takes the first one that can, which is Intel's on this PC.
- **Each picture needs a later time than the one before,** or angiogram leaves it out on Linux. The Mac's viewer gives all of them 0, which only works there.
- **Decoding with the copy to memory, on the Radeon,** with ffmpeg's moving test picture at 60 a second and about 40 Mbps, in milliseconds (middle of about 240 pictures):

| | AV1 | H.264 | HEVC, 10 bits |
|---|---|---|---|
| 1920x1080 | 6.0 | 6.5 | 7.9 |
| 3840x2160 | 15.2 | 12.8 | 19.9 |
| 7680x2160 | 16.5 to 19 | Not tried | 44 at 40 a second |

- **The card saves power here too.** At 7680x2160 with only 40 pictures a second, AV1 took 33 ms instead of 16.5: the card's video part ran at 812 of 2934 MHz. On the PC's own server that's switched off while someone watches, but a client that looks at another computer has no right to do that.
- **The copy costs about as much as decoding.** With ffmpeg at full speed, a picture of 7680x2160 in AV1 took 6.5 ms without the copy and 12.8 with it. So pictures should stay on the card, which angiogram can't do on Linux yet.
- **When decoding can't keep up, the delay grows,** to over a second in the tests at 7680x2160. Nothing limits that yet.
- **Intel's graphics** took 15.1 ms for AV1 at 7680x2160 with 40 a second, and 8.3 at 3840x2160 with 60.
- **Lost packets:** with 3% and with 20% thrown away, no picture was given up.
- **Not checked:** a real server, whether the pictures are right (only their size, and that they aren't a single color), and the network.

#### HDR (28 December 2026)

With HDR on in Windows, the picture looked washed out: the old way to capture squeezes HDR into 8 bits, and everything after it was made for plain color. Now the server captures light itself (`DuplicateOutput1`, 16-bit floats), and either sends HDR10 as 10-bit HEVC or turns it into correct plain color.

- **The viewer asks for it.** It says whether it wants HDR and its screen can show it. Older viewers never do, so they get H.264 in plain color. A bit in each frame says which one it is.
- **White is 100 nits on the way,** because macOS shows that as its own white. The PC scales its picture to that, whatever its own white is, and says how bright its brightest is.
- **Three ways to HDR video.** Direct2D can't draw into 10-bit formats, and cards differ in what their video conversion takes. The server sends 8 known colors through each way when it starts HDR, and takes the first that's right within 6 of 1023. If none is, or the encoder fails, it goes back to plain color after three tries.
- **Checked on the Mac:** a 10-bit HEVC picture with known colors comes out of the decoder and window within 1 of 1023. Measured as light on the Mac's own screen, 100 nits is 1.00 times its white, and 200 nits is 1.98 to 2.01 times.
- **Checked in the VM:** switching to HDR and back while connected, going back to plain color when the card can't do it, and HDR to plain color exactly.
- **The VM couldn't show** a real screen in HDR, or the Radeon's conversion and HEVC encoder. The real PC did, see "HDR on AMD cards" below.

#### Control strip (28 December 2026)

A strip like the one in Mac OS 9, with a menu for each icon (`viewer/strip.blood`). Every choice goes the same way as one from the menu bar.

- **Drawn dot by dot in Blood,** without image files: one layer for the strip and one for the open menu, over the picture. Only the words are text layers. A dot is 3 pixels on a Retina screen, so it stays sharp.
- **The picture keeps moving while a menu is open.** macOS's own menus stop our loop until they close.
- **Measured:** the time from drawn to shown, at about 85 pictures a second, 350 or more pictures each. In a window the middle was 19.8 ms without the strip, 19.9 folded, 20.1 open and 19.9 with a menu. In full screen it was 20.0, 19.6, 19.6 and 19.9. The differences are noise.
- **Checked with real mouse events:** clicks on the strip and the one that closes a menu never reach the PC, and those beside it do. In the VM, choosing a resolution in the strip switched the PC.
- **Stats for Nerds (0.9.0, 29 December 2026),** as the user asked: the numbers from the title bar are in a small window on the strip, off at first. The title bar only has the PC's name. With it, pictures from a pretend PC took 19.8 ms from drawn to shown (middle), as without it before. Not measured in full screen or in a game. The user confirmed that it works on the real PC.
- **Only the Mac app changed** for it, so the PC needed no update.

#### HDR on AMD cards (0.7.1, 28 December 2026)

On the real PC (Radeon RX 7900 XTX) 0.7.0 fell back to plain color, because none of its three ways to HDR video passed the color test. The new control strip showed it. `server.exe check` said why:

- **HDR10 in 16 bits:** refused.
- **HDR10 in light's format:** all colors wrong. The numbers match, to within 1 of 1023, a card that takes them for plain light in HDR's range of colors.
- **Light:** exact, except for a green that plain color can't show. The card cuts off numbers below zero. Direct2D doesn't, as the VM shows.

So there's a fourth way: light in HDR's range of colors, where nothing is below zero, declared as HDR10. If no way is fully right, the server now takes one that gets all the colors right that plain color can show as well, instead of giving up on HDR.

- **Tested in the VM:** Direct2D's part, to within 1 of 1023, also with plain white at 240 nits. The VM's card can't do the rest.
- **Works on the real PC:** the new way gets all the test colors right, to within 1 of 1023, and the server uses it. The control strip says "Showing HDR". AMD's encoder takes 3.2 ms per picture for HDR in HEVC (middle, 1920x1200), and 4.6 ms for plain color in H.264.

#### Several PCs (0.8.0, 28 December 2026)

Built on 28 December 2026. Only the Mac app changed.

- **One list, one Touch ID.** `pcs` holds a key pair and a name for each PC, locked by one key in the Secure Enclave. A new key locks it each time it changes, so adding a PC needs no further Touch ID. The older file `paired` is read if there's no list yet, and is only deleted when you forget a PC.
- **PCs can't mix.** Each has its own secret on the Mac. Only the chosen PC's call fits the keys in use, and the others go on calling without an answer.
- **One window for all of it.** Pairing, naming, forgetting and the list itself are pages of one ordinary window. Its buttons report like menu items, so the picture goes on and the PC you see stays connected. At first these were macOS's alerts, kept open without `runModal`. That call also lays an alert out, so the pairing one came up empty and cut off on the user's Mac. Alerts can't be photographed, which is why the tests missed it. The window can.
- **A phone waits for the call,** as the user asked (0.9.0, 29 December 2026). After a second without a call, the window shows a red phone with the icon's spiral in its dial, turning. When the PC calls, the receiver rattles until the first picture is there, usually well under half a second. The picture isn't held back for it. The pairing page has a small one. macOS moves them by itself, and they keep still if macOS is set to reduce motion (that setting wasn't tried).
- **Tested** with the VM and a pretend PC in it: 15 switches took 0.1 to 0.7 seconds, and both PCs got input every time. Also taking over a pairing made by the old version, a first start, cancelling, renaming, forgetting, and waiting for a PC that's off.
- **Not tested:** two real PCs with somebody signed in, and Touch ID on a list with more than one PC. The test key asks for no fingerprint, and everything else about it is the same.

## Security

This program can see the lock screen and type on it, so a flaw could hand over the whole PC.

- **Use it only on your LAN or a VPN such as Tailscale or WireGuard.** Never open a port to the internet. Blood's cryptography is unaudited, and its ownership checker has known gaps.
- **Split it in two.** The part that reads network data runs with few privileges. A small SYSTEM helper only captures the screen and injects input.
- **Unpaired devices get no reply.** Pairing must be started at the PC.
- **PINs and keystrokes are never logged.** A PIN is only stored if you turn on unlocking with Touch ID, and then only on the Mac.

## Risks

| Risk | What we do |
|---|---|
| Lock-screen control is fragile. Microsoft documents that capture there needs SYSTEM, and other tools do it, but one RustDesk user reported the sign-in page not showing on Windows 11 (I did not confirm if it is fixed) | Experiment A comes first |
| Blood's Windows support is experimental, and it had four releases in three days | Pin one version. Upgrade only between milestones |
| Media Foundation may add delay on some GPUs | Measure in experiment B; vendor API as fallback |
| Windows can't capture without an active display | Keep a monitor connected or use an HDMI dummy plug. A virtual display needs a driver, which we won't write |
| Touch ID with hardware-stored keys may need a signed Mac app | Fall back to a Keychain key plus a Touch ID prompt |

Face and fingerprint will still only work at the PC. Only the PIN can be typed remotely.

## Who runs what

Experiments C and half of D can be built and tested on this Mac. A, B and everything from milestone 1 on also need the Windows PC, with Blood, Clang and Visual Studio Build Tools installed there.

**Order:** experiment C, then A in a virtual machine, then the milestones on the real PC. The Radeon's encoder passed `server check`, which covers experiment B. What's left is in the first paragraph.

## Sources

- [Blood FFI guide](https://github.com/anomalyco/blood/blob/dev/docs/guide/ffi.md), [Windows guide](https://github.com/anomalyco/blood/blob/dev/docs/windows-bootstrap.md) and [security policy](https://github.com/anomalyco/blood/blob/dev/.github/SECURITY.md)
- [Parsec on its video pipeline](https://parsec.app/blog/description-of-parsec-technology-b2738dcc3842), [its network protocol](https://parsec.app/blog/a-networking-protocol-built-for-the-lowest-latency-interactive-game-streaming-1fd5a03a6007) and [its latency claim](https://parsec.app/technology)
- [Microsoft: DuplicateOutput and the secure desktop](https://learn.microsoft.com/en-us/windows/win32/api/dxgi1_2/nf-dxgi1_2-idxgioutput1-duplicateoutput)
- [NVIDIA encoder guide](https://docs.nvidia.com/video-technologies/video-codec-sdk/13.0/nvenc-video-encoder-api-prog-guide)
- [RustDesk issue 14874](https://github.com/rustdesk/rustdesk/issues/14874)
