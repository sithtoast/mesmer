# Experiment A: the lock screen

Can a Blood program see the Windows lock screen and type your Hello PIN on it, with "only allow Windows Hello sign-in" left on? It passed in a Windows 11 virtual machine with a local account. **The real test is a PC with a Microsoft account**, because the Hello-only setting restricts only those.

## What it does

1. Adds a temporary Windows service, which opens a test window with full system rights. The service is removed right away.
2. Asks for your PIN in that window. It doesn't show on screen.
3. Locks the PC and saves two pictures of the lock screen.
4. Types the PIN **once** and reports whether the PC unlocked.

Before every key, it checks that the PC is locked and the sign-in page has the keyboard, so your PIN shouldn't end up in another program. The PIN is not saved, logged or sent anywhere. It never retries, so it can use up only one PIN attempt.

## Set up the PC (once)

You need 64-bit Windows 10 or 11 on an Intel or AMD processor. In PowerShell:

```powershell
winget install --id Microsoft.VisualStudio.2022.BuildTools --override "--wait --passive --add Microsoft.VisualStudio.Workload.VCTools --includeRecommended"
winget install --id LLVM.LLVM
winget install --id Microsoft.VCRedist.2015+.x64
Invoke-WebRequest https://raw.githubusercontent.com/anomalyco/blood/v0.0.22/tools/install/install.ps1 -OutFile install-blood.ps1
powershell -ExecutionPolicy Bypass -File .\install-blood.ps1 -Version 0.0.22
```

Then open a new PowerShell window so it can find `blood`.

## Build

Copy this folder to the PC, open PowerShell in it, and run:

```powershell
blood test
blood build a_lockscreen.main --release -o a_lockscreen.exe
```

## Run

1. Save your work, and make sure you know your PIN and are at the PC.
2. Check that **Settings > Accounts > Sign-in options > only allow Windows Hello sign-in** is on.
3. Cover the camera, so face sign-in can't unlock the PC first.
4. Open PowerShell **as administrator** in this folder and run `.\a_lockscreen.exe`.
5. Follow the new window. When the sign-in page appears, you have 20 seconds: if it isn't asking for your PIN, click **Sign-in options** and choose the PIN. Don't type anything.
6. Leave the PC alone until it unlocks. If it hasn't after about a minute, sign in yourself.

## Results

`result.txt` has the outcome. Also open the pictures:

- `1-lock-screen.bmp` should show the lock screen.
- `2-pin-page.bmp` should show the empty PIN box.
- `3-after-pin.bmp` exists only if the PIN didn't unlock the PC.

**It passes if** both pictures are right, the PIN unlocked the PC, and Hello-only was on. The pictures can show your name and email address, so look before sharing them.

## If something goes wrong

- **Your antivirus blocks it:** don't turn protection off. Typing on the lock screen looks suspicious by nature. Note the message and stop there.
- **"create the temporary service" fails with code 1073:** an old copy is still there. Run `sc.exe delete BloodLockTest` as administrator.
- **Finished with it:** delete `a_lockscreen.exe` and the pictures.

## Files

`main.blood` is the test in order. `typing.blood` handles the PIN and keys, `capture.blood` the pictures, `service.blood` the system rights, and `win.blood` lists every Windows function used.
