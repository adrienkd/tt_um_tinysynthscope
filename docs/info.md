<!---

This file is used to generate your project datasheet. Please fill in the information below and delete any unused
sections.

You can also include images in this folder and reference them in the markdown. Each image must be less than
512 kb in size, and the combined size of all images must be less than 1 MB.
-->

## How it works

Tiny SynthScope is a small waveform synthesizer with a built-in VGA oscilloscope display. A gamepad selects the waveform and the pitch, the signal is sent to a speaker as a PWM audio stream, and the same waveform is drawn live on a VGA monitor.

The design is made of six modules:

- **`tt_um_tinysynthscope`** (top level): reads the gamepad, stores the user settings (waveform, frequency, pause state) and connects all the other blocks.
- **`gamepad_pmod`**: interface for the Gamepad Pmod by Psychogenic Technologies (Pat Deegan, Apache-2.0). It reads the 12 button states of an SNES-style controller through a serial link (data, clock, latch).
- **`waveform_generator`**: a 24-bit phase accumulator. At every clock cycle it adds `phase_inc` to the phase, and the top bits of the phase are converted to an 8-bit sample (square, triangle, sawtooth or sine).
- **`audio_pwm`**: converts the 8-bit sample into a 1-bit PWM signal by comparing it with a free-running 8-bit counter. The PWM carrier is about 98 kHz (clock / 256).
- **`hvsync_generator`**: generates the standard VGA 640x480 @ 60 Hz timing (hsync, vsync, pixel position).
- **`vga_renderer`**: draws the oscilloscope screen. A phase accumulator advances by one step per pixel, so the waveform is computed once per pixel without any multiplication. Each pixel is connected to the previous one with a vertical segment, which gives a continuous trace.

### Audio frequency

The output frequency is:

```
f = phase_inc * f_clk / 2^24
```

With the default `phase_inc = 293` and a 25.175 MHz clock, the output is about 440 Hz. The value can be changed between 32 (about 48 Hz) and 12000 (about 18 kHz).

### Display

- 64-pixel cyan grid, white center axis at y = 240.
- The trace amplitude is +/-64 pixels around the center axis.
- The horizontal scale follows the audio frequency (`display_step` is proportional to `phase_inc`). At the default frequency, one cycle is about 256 pixels wide.
- The trace scrolls by 1/16 of a cycle at each frame.
- The trace color shows the selected waveform: green = square, cyan = triangle, yellow = sawtooth, magenta = sine.
- A 16x16 square in the top-left corner shows the audio state: red = paused, green = playing.

## How to test

1. Connect a VGA monitor (through the TinyVGA Pmod), the Gamepad Pmod with a controller, and the Audio Pmod with a speaker or headphones (see below).
2. Set the clock to 25.175 MHz (25 MHz also works on most monitors, but the audio pitch will be slightly lower).
3. Reset the design. The monitor shows the grid and a magenta sine wave. Audio starts **paused** (red square in the top-left corner).
4. Press **Start** to turn the audio on (green square). Press **Start** again to pause.
5. Use the buttons:

| Button | Action |
|--------|--------|
| A | Square wave |
| B | Triangle wave |
| X | Sawtooth wave |
| Y | Sine wave |
| Right | Increase frequency (about +6 % per step) |
| Left | Decrease frequency (about -6 % per step) |
| Start | Play / pause audio |

Holding Left or Right repeats the step automatically after about half a second. Select, Up, Down, L and R are not used.

If no gamepad is connected, all buttons read as released: the default sine wave is displayed and the audio stays paused.

## External hardware

- **Gamepad Pmod** by Psychogenic Technologies, with an SNES-compatible controller: https://github.com/psychogenic/gamepad-pmod
  - `ui[4]` = latch, `ui[5]` = clock, `ui[6]` = data
- **TinyVGA Pmod** and a VGA monitor, connected to the dedicated output pins `uo[7:0]`.
- **Audio Pmod** (mono audio output with a low-pass filter), connected to the bidirectional pins. The PWM audio signal is on `uio[7]`. Connect a speaker or headphones to it.
