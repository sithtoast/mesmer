# Mesmer: remote desktop in Blood

A Windows service and a Mac app. You see and control the PC from the Mac, from its sign-in page on, while Windows' "only allow Windows Hello sign-in" setting stays on. Its sound plays on the Mac, a game controller connected to the Mac works in the PC's games, copied text, pictures and files are shared, and the PC can switch to a resolution that suits the Mac. The [plan](../PLAN.md) has the rest.

This guide is about Windows. [A Linux PC](#a-linux-pc) has a part of its own.

## Set up the PC, once

Open PowerShell with **Run as administrator**, in the folder with `server.exe`:

```powershell
.\server.exe install
```

That copies it to `C:\Program Files\Mesmer` and starts it as a service, now and whenever the PC starts. Run the same to update it. That keeps your pairing. You can add a maximum height and a bitrate in Mbps, such as `install 1080 20`. The defaults are 1440 and 30. Pictures are never wider than 4096 pixels, because graphics cards tend to refuse more. If yours refuses that too, the server tries smaller ones.

**Windows Defender may remove it,** calling it `Behavior:Win32/DefenseEvasion.A!ml`. That's a guess from its behavior: a new, unsigned program that installs a SYSTEM service. Whether to allow it is your decision. An exception means Defender no longer protects you from that file, even if it has a flaw. An exclusion for just `C:\Program Files\Mesmer\server.exe` is narrower than "Allow on device", which allows that warning for every program.

**Coming from 0.11.0 or earlier,** when the folder and the service were still called Blood Remote? The same command moves them to the new name, with your pairing. It removes the old one only after the new one has kept running for 15 seconds, and goes back to it otherwise.

- **Do this at the PC, not through Mesmer,** as the connection ends during the move.
- **An exclusion in Windows Defender for the old folder** doesn't cover the new one. If you had one, decide about the new folder before the move. The old exclusion is no longer needed.
- **The mouse driver** keeps its old name in Windows, and so do the Mac's settings in `~/.blood-remote`.

## Pair, once

1. Open **Mesmer** on the Mac. A window shows what to run on the PC, with a button that copies it.
2. Run that on the PC, in the same administrator window. It ends with the Mac's addresses, such as `pair 192.168.1.20`.
3. Both show a 6-digit code. If they're the same, say yes on both.
4. Give the PC a name, such as "Gaming PC". Only your Mac uses it.

## Several PCs

The Mac remembers up to 8 PCs. You see one at a time, and one Touch ID when you open Mesmer is enough for all of them.

- **To add one,** install the server on it, choose **PC > Pair Another PC** and follow the steps above.
- **To switch,** choose a PC in the **PC** menu or under the monitor icon in the control strip. The PC you leave gets its resolution and windows back, as if you had closed Mesmer. If the other one is off, Mesmer waits for its call beside a phone, and you can switch back meanwhile.
- **Each PC has its own settings,** such as resolution, windows, sound and HDR. Mesmer opens the PC you used last.
- **To rename or forget one,** choose **PC > Manage PCs**. That window lists them all, and you can switch and pair there too. The only PC can't be forgotten. A PC you paired before there was a list is called "My PC" at first.
- **If the list can't be opened,** run `"out/Mesmer.app/Contents/MacOS/viewer" pair` to start a new one.

## A Linux PC

This is an early version. It has only run on one PC, with Fedora 45, GNOME on Wayland and an AMD Radeon RX 7900 XTX. It needs a graphics card that can encode AV1, and a Mac with an M3 or later.

```
chmod +x mesmer
sudo ./mesmer pair 192.168.1.20
sudo ./mesmer run
```

Use your Mac's address, which Mesmer on the Mac shows while it waits. Compare the 6-digit codes, as with Windows. `run` lets the Mac in until you press Ctrl+C there, or close that window. It doesn't start with the PC by itself.

- **What works:** the picture, also of the lock screen, the keyboard and the mouse. With GNOME also the resolution, and copying text, pictures and files. Copying has only been tested without a real GNOME so far.
- **What doesn't yet:** sound, HDR, the pointer's own picture, zoom, controllers, unlocking with Touch ID, and finding the Mac by its name.
- **It runs as an administrator,** as it takes the picture from the graphics driver. The part that reads the network gives up those rights first.
- **While you're connected to an AMD card,** its video part stays at full speed, which takes more power. It goes back when you disconnect.
- **How fast it is:** `sudo ./mesmer run stats` says every 10 seconds how the graphics card is doing.
- **Files from the Mac** are first kept in `~/.cache/mesmer`, and deleted when a viewer connects again. The keys are in `/etc/mesmer`.

## More than one address

The PC can look for the Mac at up to 8 addresses, such as one on your home network and one on Tailscale. It calls them in turn, a fraction of a second apart, and uses the first that answers. If that one stops working, it finds another by itself about 5 seconds later.

You don't have to pair again. The Mac's window shows its current addresses while it waits for the PC. In PowerShell opened with **Run as administrator**, on the PC:

```powershell
& "C:\Program Files\Mesmer\server.exe" addresses 192.168.1.20 100.101.102.103
```

- **List the fastest first.** It gets a small head start, so at home the local network is used and not Tailscale.
- **The list replaces the old one,** so include every address you want to keep. Without any, the command shows the current list.
- **If the viewer is open,** it loses the PC for a moment. If none of the addresses is right, only the Mac's name on the local network is left to find it by, so check them before doing this from far away.
- **For Tailscale,** both computers need it running, on the PC also before anyone signs in ("Run unattended" in its menu).
- Only IPv4 addresses work.

## Every day

Open **Mesmer**, and use Touch ID or your Mac password. If the PC is locked, press Space and type your PIN on its own sign-in page.

## Unlocking with Touch ID

This is off unless you turn it on. Choose **PC > Keep This PC's PIN for Touch ID** and type the PIN of Windows Hello. From then on, when the PC is locked, click the lock in the control strip or press **Control-Option-Command-U**, and touch the sensor. Mesmer opens the sign-in page and types the PIN.

**What it means:** this Mac can then unlock the PC with one touch. If that's too much, leave it off and type the PIN yourself.

- The PIN is stored only on this Mac, encrypted to its Secure Enclave. It opens only for the fingers that Touch ID knew when you saved it. After adding a finger, save the PIN again.
- It's sent only while Windows asks for the PIN, and once for each touch. If Windows doesn't accept it, Mesmer deletes it, so it can't use up your tries.
- Choose the menu item under **PC** again to delete the PIN. Forgetting the PC deletes it too.
- If Windows shows the password box or something else, choose the PIN under **Sign-in options** first.
- Both sides need a version that has this.

## The control strip

At the bottom left of the picture is a strip like the one in Mac OS 9. Each icon shows how something is, and has a menu:

| Icon | Shows | Menu |
|---|---|---|
| Monitor | A green light while connected, a red one if not | Your PCs, the PC's version, close Mesmer |
| Bars | Pictures a second. 0 means that nothing moves on the PC | What the PC draws and sends, how long encoding and the network take, and Stats for Nerds |
| Frame | | Resolution, Windows' zoom, and magnifying |
| Sun | Bright while you see HDR | HDR on or off, and why you don't see it |
| Speaker, clipboard, controller | Crossed out while off | Their switches |
| Crosshair | A red dot in Game Mode | Game Mode, and the mouse for games |
| Lock | Yellow while the PC is locked and you saved its PIN. Then a click unlocks it with Touch ID. Open while the PC isn't locked, crossed out without a PIN | Unlock with Touch ID, and keeping the PIN |

- **Fold it** with the tab at its right end or the box at its left. Click the tab to unfold it. Mesmer remembers which it was, and folds it by itself while a game has the mouse.
- **Stats for Nerds** opens a small window on the strip: the picture's size and speed, whether it's in HDR, how bright the PC's screen and this one can go, the delay at each step, how much arrives, and how much gets lost on the way. The delays stay as they were while nothing moves. It stays open in games and in full screen, until you click its box or choose it again. It's also under **Mesmer**, and works without the strip.
- **Take it away** with **Mesmer > Show Control Strip**. Everything in it is also in the menus at the top of the screen.
- **Clicks on it stay on the Mac.** With a menu open, the next click elsewhere only closes that menu, and so does Escape.
- **It adds no delay** that we could measure, in a window or in full screen.

## Resolution

The **Resolution** menu at the top of the Mac's screen has three kinds of choices. The Mac remembers yours for each PC.

- **The PC's Own** changes nothing on the PC.
- **Match This Mac** switches the PC to the closest resolution it has, so text is easier to read. In full screen, black bars remain if the PC has none of the Mac's shape.
- **A size** does the same for that size.

The PC goes back to its own when you disconnect. On Linux, this takes GNOME.

## Magnifying

For small text, Mesmer can magnify a part of the picture, up to 8 times. Nothing changes on the PC.

| To | Do this |
|---|---|
| Magnify more or less | Spread or pinch two fingers on the trackpad, or press **Control-Option-Command-Plus** or **-Minus**, or hold those three keys and scroll |
| Switch between 2 times and the whole screen | Double-tap with two fingers |
| See the whole screen again | **Control-Option-Command-0** |

The same choices are in the **View** menu and under the frame icon in the control strip.

- **The picture follows the mouse.** Move toward an edge to see what's there. Clicks land on what you see under the pointer.
- **It gets larger, not sharper.** For sharper text, pick a higher resolution and magnify that.
- **While a game has the mouse,** you see the whole screen.
- **It ends** when you switch PCs or close Mesmer.

## Windows that don't fit

A smaller resolution can leave windows off the screen or too large for it. The **Windows** menu takes care of that:

- **Fit Windows to the Screen** is on at first. When you connect, windows that don't fit are moved into view, and made smaller if they have to be. When you leave, they go back to where they were, even if you moved them meanwhile.
- **Gather All Windows Now** does it once more, for windows that got lost along the way.
- **Zoom** sets how large Windows itself shows things, while you're connected. At a small resolution, Windows doesn't offer the largest ones and uses the closest. It's also under the frame icon in the control strip, unless the window is too low for that.

Windows on the PC's other screens come to the main one, because that's the one you see. If the PC uses a custom zoom, the zoom choices do nothing, and the PC's log says so.

## The PC's own screen

The PC's own screen changes too while you're connected. It goes back when you close the viewer, 10 seconds after a lost connection, or if the server crashes.

## Copy and paste

Text, pictures, files and folders that you copy on one computer can be pasted on the other. Text can be up to 1 MB, and a picture up to 100 MB as a PNG.

- **From the Mac:** what you copied last goes to the PC when you click into the viewer, including text you copied before opening it.
- **From the PC:** what you copy goes to the Mac while the viewer is in front.
- **Private text stays put.** Copies that a password manager marks as private aren't shared. Not every app marks them.
- **While the PC is locked,** text from the Mac waits in the PC's memory and reaches its clipboard after you sign in.
- **Turn it off** with **Clipboard > Share What You Copy**.

### Pictures

This is for screenshots, and for pictures copied from inside a program or a web page.

- **From the Mac to the PC:** the picture travels when a program on the PC first asks for it, usually when you paste. Keep the viewer open until then.
- **From the PC to the Mac:** it comes over right away. Paste once the box says it's ready.
- **If a copy has both text and a picture,** such as cells from a spreadsheet, the text is shared. If the text is only a web address, the picture is.
- **See-through parts** become white in Windows programs that can't show them.
- **Both computers need this version.** Otherwise the picture arrives as a file named `Picture.png`.

### Files

A box at the top of the picture shows the progress, the speed and the time left.

- **From the Mac to the PC:** copy in Finder, click into the viewer, and paste in Explorer. The files travel when you paste. To stop, cancel in Explorer.
- **From the PC to the Mac:** copy in Explorer while the viewer is in front. Up to 100 MB comes over right away. For more, choose **Clipboard > Get Copied Files**. Paste in Finder once the box says the files are ready. **Clipboard > Stop Copying** cancels.
- **Up to 5,000 files and folders** at a time. Links and anything that can't be read are left out. Characters that Windows doesn't allow in names become `_`.
- **Keep the viewer open** until pasting on the PC is done, because the files come straight from the Mac.
- **Files from the PC** are first kept in `~/Library/Caches/Blood Remote`. The next time the app starts, they're deleted, unless they're still on the Mac's clipboard.

macOS may ask whether Mesmer may read your Desktop, Documents or Downloads folder. Without that, it can't copy files from there.

The first time, macOS may ask whether Mesmer may paste from other apps.

## Sound

What the PC plays comes out of whatever the Mac uses for sound. Under **Sound** in the menu bar:

- **Play the PC's Sound** is on at first. Off means that the PC doesn't record or send any.
- **Silence the PC's Speakers** mutes them while you're connected, and only while the sound plays on the Mac. Afterwards they're as before, also after a power cut. On some PCs this may silence the Mac too, which depends on the sound card.

Good to know:

- It works while someone is signed in on the PC, also when it's locked.
- The PC needs a sound output that Windows lists in its sound settings. Some copy-protected video stays silent.
- It's about a twentieth of a second behind, or more on a restless network. Bluetooth headphones add their own delay.
- While a menu is open on the Mac, the sound pauses, like the picture.
- The Mac's microphone is never used.

## Slow or bad networks

This works by itself, and there's nothing to set:

- **Lost packets:** the PC sends spare ones, so most gaps are filled without waiting. Sound is sent twice for the same reason, about 3.5 Mbps in all.
- **Too little room:** the PC sends less detail for a while, and goes back up once the network allows it.

**Stats for Nerds** in the [control strip](#the-control-strip) shows the delay at each step. The title bar has the PC's name, and says so if the PC doesn't have the resolution you picked.

## Games

Many games need to know how far the mouse moves, not where the pointer is. The viewer switches by itself: while the PC hides its pointer, the game has the mouse, and your Mac's pointer is hidden too. In the game's menus, the pointer works as usual.

- **To get the mouse back,** press **Control-Option-Command-G**, or Command-Tab to another app.
- **Mouse > Game Mode** and the same keys turn the switching off and on. It's on each time you open the app.
- **If the view turns too fast,** lower the sensitivity in the game, or turn off "Enhance pointer precision" in Windows' mouse settings.
- **If menus react but things in the game's scene don't,** the PC probably has no mouse attached, see below.
- **Anti-cheat software** in some online games blocks input from remote-control programs, and a game's rules may forbid it.

### Games that need a mouse on the PC

Some games, such as Fortnite, ignore the pointer in their 3D scenes if the PC has no mouse, even if nobody uses it. A mouse on a monitor's USB hub can disappear when the monitor is off. `.\server.exe devices` shows how many mice count for such games. Either plug a mouse or its receiver straight into the PC, or let Mesmer show the PC a mouse of its own that never moves. In PowerShell opened with **Run as administrator**, in the folder with `server.exe` and `mouse.dll`:

```powershell
.\server.exe mouse on
```

- **From the Mac:** **Mouse > Give Games a Mouse if the PC Has None** turns it off and on while you're connected, and is remembered. It doesn't install anything. If the driver is missing, it says so.
- **It's only there when needed:** while you're connected and no other mouse counts. It appears about a second after you connect, and also goes away if the server crashes.
- **What it changes:** it installs a small driver, which runs outside Windows' kernel. Microsoft hasn't signed it, so Windows also gets a certificate to trust. The certificate is made on your PC, and its secret key only exists in memory until the driver is signed. If any step fails, all of it is undone.
- **Turn it off** with `.\server.exe mouse off`, which removes the driver and the certificate. `uninstall` does that too.
- **It needs Windows 11 on an ordinary (x64) PC.** Windows on ARM refuses the driver.
- **Anti-cheat software** may object to a driver like this one. If you have a real mouse attached, you don't need it.

## HDR

If the PC's screen is in HDR, Mesmer sends HDR, and the Mac shows it. There's nothing to set up. It needs 0.7.0 or later on both sides (0.7.1 if the PC has an AMD card), a graphics card in the PC that can encode HEVC with 10 bits, and a Mac screen that can show HDR.

- **White matches.** What Windows shows as plain white is the Mac's plain white, however bright "SDR content brightness" is set in Windows. Games and films go above that, as far as the Mac's screen can.
- **Turn it off** with **Resolution > HDR if the PC Uses It**. The PC then sends plain color, also from a screen in HDR: everything up to plain white looks as it should, and what's brighter becomes plain white.
- **To see how bright it gets,** open [Stats for Nerds](#the-control-strip). Both screens are in times plain white. If the PC's brightest is more than this screen can show right now, macOS dims the brightest parts to fit.
- **If HDR doesn't work on the PC,** it sends plain color by itself, and its log says why. The software encoder never sends HDR.
- **To see what the graphics card can do,** run `.\server.exe check` on the PC. It sends known colors through every way to HDR video and compares what comes out. While connected, the server uses the first way that gets them all right. If there's none, it uses one that is only wrong for colors that plain color can't show either.

## Smooth motion

While something moves, the Mac app writes down every 10 seconds how evenly pictures appear, in `~/.blood-remote/timing.txt`. It only has numbers, and keeps up to the last half hour of motion. The most telling ones:

- **drawn, sent, shown:** pictures per second that Windows drew, the server sent, and the Mac displayed. If "sent" is much lower than "drawn", the PC can't keep up.
- **uneven:** how far the time between two pictures on the Mac differs from the time between them on the PC, in milliseconds. 0 is perfect.
- **encode, network:** the first being high points to a busy graphics card, the second to the Wi-Fi.

To see how evenly Windows itself draws, run `.\server.exe gaps NAME` on the PC and go to the game within 10 seconds. After a minute it lists every gap of more than 25 ms. It works on its own, so you can compare Mesmer with another program, or with nobody connected. It only counts: no picture is copied, saved or sent.

The server asks Windows to do its small share of work on the graphics card and processor before a game's. Its log says so if Windows refuses.

## Game controllers

Connect a controller to the Mac by cable or Bluetooth, such as one for Xbox, a DualSense or a DualSense Edge. While the viewer is in front, games on the PC see an Xbox controller. The PC needs no driver.

- **Check that it works on your PC:** choose **Controller > Test on the PC**. A small window opens there and says how it went after a few seconds. You don't need a controller for this, but the PC must be unlocked.
- **PlayStation buttons:** ✕ is A, ○ is B, □ is X and △ is Y. Pressing the touchpad does the same as Create, which is View on Xbox. Games show pictures of Xbox buttons, unless they have a setting for it.
- **Not passed on:** rumble, adaptive triggers, motion, swiping on the touchpad, and the PS or Xbox button.
- **The Edge's back buttons** work if its own profile sets them to an ordinary button. As extra buttons they don't.
- **One controller at a time,** the one you used last. **Controller > Use This Mac's Controller** turns this off.
- **Nothing stays pressed.** Everything is let go when you switch to another Mac window, or half a second after the connection is lost. The PC's controller disappears when you close the viewer.
- **The PC's log** says so if Windows refuses to show a controller.

`"out/Mesmer.app/Contents/MacOS/viewer" pads` lists what macOS calls each button, and which are pressed.

## Keyboard and mouse

Click the window to start. That first click only brings it to the front.

| On the Mac | On the PC |
|---|---|
| Control, Option, Shift | Ctrl, Alt, Shift. So copy is **Control-C**, not Command-C |
| Command | Windows key. A tap opens the Start menu |
| Delete, Fn-Delete | Backspace, Delete |
| F13, F14, F15, keypad Clear | Print Screen, Scroll Lock, Pause, Num Lock |
| Two-finger click and scroll | Right click, scrolling in both directions |

- **Letters follow the PC's keyboard layout.** The Mac sends which key you pressed, not which letter.
- **macOS keeps some shortcuts,** such as Command-Tab and Command-Space. For switching windows on the PC, use Option-Tab.
- **Nothing stays pressed.** The PC lets go of everything when you switch to another Mac window, close the viewer, or lose the connection for 1.5 seconds.
- **It also works on the sign-in page.** It should work in administrator programs and on Windows' dimmed permission prompts too, but those haven't been tested. Command-L locks the PC.

## Good to know

- **The PC calls the Mac**, on UDP port 47800, so Windows' firewall can stay as it is. If the Mac's address changes on the local network, the PC finds it by name. A firewall on the Mac, such as Little Snitch, may ask about it.
- **Use it only on your own network or a VPN.** Everything is encrypted and strangers get no answer, but Blood's cryptography has not been audited, and this program can control the whole PC.
- **The PC needs a screen** or a dummy plug, and must be awake.
- **It shows the screen at the PC itself.** If you're connected with Windows' own Remote Desktop, that's the sign-in page, and signing in there ends the Remote Desktop connection. Your programs stay open.
- **On Wi-Fi, the picture may stutter twice a second.** That's Apple's device link (AWDL) borrowing the radio. `sudo ifconfig awdl0 down` on the Mac stops it, along with AirDrop and Sidecar, until you run the same with `up`.
- **Problems on the PC** are written to `C:\Program Files\Mesmer\log.txt`. What you type or copy never is, nor the names of files.
- **Remove it** with `.\server.exe uninstall`, from a copy outside Program Files. That deletes its keys too.
- If Windows says that VCRUNTIME140.dll is missing, install Microsoft's [Visual C++ runtime (x64)](https://aka.ms/vs/17/release/vc_redist.x64.exe).

## How it's kept safe

| Part | Runs as | Can do |
|---|---|---|
| Service | SYSTEM | Start the screen and network parts, nothing else |
| Screen | SYSTEM, at the PC's screen | Capture and press keys. Never touches the network |
| Network | A limited service account without privileges | Talk to the Mac. Can't write files or see the screen |
| Clipboard | The person signed in, while a viewer is connected | Read and change the clipboard, and read files that were copied |
| Sound | The person signed in, while a viewer plays sound | Record what the PC plays, and mute its speakers |
| Controller | SYSTEM, while a controller is connected to the Mac | Show a virtual controller and press its buttons |
| Paste | The person signed in, once files were copied on the Mac | Hand those files to Explorer, which saves them |

The PC's key is readable only by the system and administrators. The Mac's key is encrypted to its Secure Enclave, which needs Touch ID or your password each time.

## Which version is it

A version looks like `0.6.0 (12, a1b2c3d)`: the release, the build number, and the commit it was built from. "changed" at the end means that it had changes that weren't committed yet.

- **On the Mac:** **Mesmer > About Mesmer** shows the Mac's version and the PC's, which Blood built it, and the packages of others that are in it. There is one: [angiogram](https://github.com/sithtoast/angiogram), which has the Mac's video chip decode the video. Mesmer draws and plays with macOS itself.
- **On the PC:** `.\server.exe version`. Every command you type also starts with it, and so does the log each time the service starts.
- **If the two releases differ,** the Mac says so once after connecting. They still work together. A different build of the same release isn't mentioned.

## Build it

On the Mac, `./make-app.sh` builds `out/Mesmer.app`. The first time, and after a new version of angiogram, run `blood pkg fetch` in this folder before that. It needs git and the internet.

The server has to be linked on a PC. `./stamp.sh FOLDER server` on the Mac copies the source to an empty folder, with the build number filled in and without the Mac's part, so there's nothing to fetch on the PC. Take that folder there. With the setup from the [lock-screen test](../experiments/a_lockscreen/README.md#set-up-the-pc-once), run this in it:

```powershell
blood build server.main --release --target windows-x64 -o server.exe
```

Put that `server.exe` in `out` on the Mac, and `./pack-pc.sh` makes `out/mesmer-pc.zip`. It refuses a server that was built from another commit. Built without `stamp.sh`, a program calls itself "test build".

**The Linux server:** `./stamp.sh FOLDER linux` copies its source, and this builds it on the Mac:

```
BLOOD_CC=... BLOOD_CPU=generic blood build linux.main --release --target x86_64-unknown-linux-gnu -o mesmer
```

`BLOOD_CC` is a script that runs clang with `--sysroot` and `-fuse-ld=lld` on a folder with Linux's C library, as Heparin's `docker/build` does.

**What changed** goes in the [changelog](../CHANGELOG.md), under "Unreleased" and in the same commit as the change. It's for the people who use Mesmer, so leave out what they can't notice.

**A new release:** change the number in `core/version.blood`, give "Unreleased" in the changelog that number and the day, such as `## 0.11.0 - 2027-01-01`, commit, build all three programs, and tag that commit, such as `git tag v0.6.0`. To sign the Mac app with a Developer ID, build it with `MESMER_SIGN="Developer ID Application" ./make-app.sh`. Then have Apple check it with `notarytool`, and attach the result with `stapler`.

`server.exe check` lists the PC's graphics cards and encoders and times them. `blood test` runs the tests. The encryption is checked against a published Noise test vector.

| Folder | What's in it |
|---|---|
| `core` | Encryption, pairing, packets, video frames, input and controllers that survive lost packets, sound, pointer pictures. Shared by both sides. Also the colors and shapes for the icon and the phone |
| `server` | Windows: the service, screen capture, encoding, recording sound, sending, pressing keys, moving the mouse and showing a controller |
| `linux` | Linux, not finished: pairing, the screen as AV1, keyboard and mouse. With GNOME also the resolution, and copying text, pictures and files. No sound yet |
| `icon` | Draws the app's icon while `make-app.sh` runs |
| `viewer` | Mac: key storage, receiving, decoding, drawing, playing sound, reading the keyboard, mouse and controllers |

## License

[MIT](../LICENSE).
