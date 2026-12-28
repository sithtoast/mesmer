# Experiment C: video decode and display on the Mac

A Blood program that makes a moving 2560x1440 clip, encodes it to H.264 in memory, then decodes the raw bytes in hardware and draws them in a window at 60 fps. There are no C, Objective-C or shader files.

```sh
export PATH="$HOME/.blood/bin:$PATH"
blood run --release              # about 15 seconds; a window floats on top
blood run --release -- all       # also times the slower "plain copy" route
blood run --release -- nosync    # display sync off
blood run --release -- diagnose  # decode only, NV12 against BGRA
```

- `apple.blood`: Apple C functions
- `codec.blood`: test clip, encoder, decoder, picture check
- `screen.blood`: window and drawing
- `main.blood`: timing and report

Results are in [PLAN.md](../../PLAN.md#experiment-c-results-24-december-2026).
