# Dictation

The microphone key on the on-screen keyboard transcribes speech into the field
being edited. Offline, on the device, with no account and no network — a car
goes through tunnels and garages, so a cloud recognizer cannot be the only path.

## Shape

```
mic key  →  SpeechController  →  QAudioSource (16 kHz mono PCM)
                              →  endpointing (stops when you stop talking)
                              →  WAV in /tmp
                              →  whisper-cli (child process)
                              →  Keyboard.append(text)
```

`SpeechController` is exposed to QML as the `Speech` context property. The
keyboard binds the key's enabled state to `Speech.available` and its pressed
look to `Speech.listening || Speech.busy`, and appends `textRecognized` into the
buffer at the caret.

whisper runs as a **child process rather than a linked library** deliberately: it
keeps a 56 MB model out of the UI's address space, lets the engine or the model
be replaced without rebuilding elise, and means a crash inside inference cannot
take the interface down.

## Endpointing

You tap once and talk; the clip ends by itself. Naive fixed-threshold silence
detection does not survive a moving car, so the first 300 ms of every session is
measured as room tone and the gate is set to three times that floor (with an
absolute minimum for a quiet room). The floor is frozen once measured —
recomputing it mid-phrase would drag the gate up over the speaker's own voice.

Tapping the key again ends the clip early. Closing the keyboard cancels
capture outright, so a dropped keyboard never leaves the mic open or drops
transcribed text into whatever opens next.

## Model choice is a latency decision

Measured with whisper.cpp's own 11 s `samples/jfk.wav`, x86 laptop, 3 threads:

| model | size | time | speed |
|---|---|---|---|
| `base-q5_1` | 56 MB | 2.9 s | 3.8x realtime |
| `small-q5_1` | 182 MB | 10.1 s | 1.1x realtime |

Transcripts were all but identical on that clip. The Pi 5's four A76 cores are
several times slower, which puts `small` under realtime there — a four second
phrase would outlast anyone's patience. **The image can grow; the CPU cannot**,
so size is not what picks the model.

`small-q5_1` is genuinely better at Portuguese and remains the upgrade to make
if the numbers ever allow it. `whisper-bench` ships on the image for exactly
that measurement — take it on the device, not by feel.

## Configuration

| Variable | Default | Notes |
|---|---|---|
| `ELISE_WHISPER_BIN` | `whisper-cli` on `PATH` | |
| `ELISE_WHISPER_MODEL` | first `ggml-*.bin` under `/usr/share/whisper.cpp` | |
| `ELISE_SPEECH_LANG` | `pt` | whisper language code |

`Speech.unavailableReason` names whichever of microphone / engine / model is
missing, so a greyed-out key can always explain itself.

## Desktop

`scripts/dev.sh` wires this up for a host run: it points `ELISE_WHISPER_MODEL`
at `~/.cache/elise-whisper/` and only sets `ELISE_WHISPER_BIN` when `whisper-cli`
is not already on `PATH`, so installing the distro package takes over silently.

```bash
sudo pacman -S whisper-cpp     # engine (Arch; other distros vary)
mkdir -p ~/.cache/elise-whisper
curl -fL -o ~/.cache/elise-whisper/ggml-base-q5_1.bin \
  https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-base-q5_1.bin
```

## Device

`package/whisper-cpp/` builds the engine and installs the model to
`/usr/share/whisper.cpp`. The model is fetched as an extra download so Buildroot
hashes it like any other source and `make source` still works offline.

`GGML_NATIVE=OFF` is not optional: it defaults on and compiles with
`-march=native`, which in a cross build means the *build host's* architecture.

The Pi 5 has no microphone of its own. The image already carries ALSA and
PipeWire, so a USB or Bluetooth mic is enough; without one, `Speech.available`
is false and the key stays greyed.
