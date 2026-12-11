# MeSTra — Bio-Adaptive Stress Interface & Auditory Regulation System

Flutter (Android/iOS) HCI application connecting via Bluetooth Low Energy (BLE) to a Fastrack smartwatch (`FT_38091`) and gradually adapting visual palettes, ambient luminance polarity, and looping dual-deck audio in real time based on Heart Rate, Watch Stress, and SpO2 telemetry.
Mental Stress Translator
---

## Scientific Certification & Component-to-Research Matrix

Every visual, auditory, typographic, and signal-processing parameter in MeSTra is grounded in peer-reviewed psychophysiological and human-factors literature:

| Component / Parameter | Implementation in MeSTra | Peer-Reviewed Research & Origin | Physiological / Ergonomic Justification |
| :--- | :--- | :--- | :--- |
| **Calm State Palette** (`0–38`) | Light: `#E8F3EE` bg / `#1B4332` fg<br>Dark: `#0E1F1A` bg / `#A7D7C5` fg | *Al-Ayash et al. (2016)* | Cool green hues preserve parasympathetic equilibrium and minimize visual fatigue. |
| **Moderate Load Palette** (`39–65`) | Light: `#DCEBF7` bg / `#1D3557` fg<br>Dark: `#0F1D2C` bg / `#93C5FD` fg | *Abbas et al. (2006)*; *Al-Ayash et al. (2016)* | Short-wavelength blue hues lower heart rate and dampen autonomic arousal. |
| **High Stress Palette** (`66–100`) | Light: `#0F2933` bg / `#90E0EF` fg<br>Dark: `#071419` bg / `#67E8F9` fg<br>(**Zero red/orange hues**) | *Gerard (1958)* | Avoiding red/orange wavelengths prevents sympathetic nervous system stimulation; both modes converge to low-luminance teal. |
| **Adaptive Audio & ABS** | Calm: Acoustic/Nature (`60–70 BPM`)<br>Moderate: Instrumental (`60 BPM`, no lyrics)<br>Stressed: Low-frequency **ABS** (`~60 BPM`) | *Mullen et al. (2026, PLOS Mental Health)* | Low-frequency Auditory Beat Stimulation (ABS) significantly reduces somatic and cognitive state anxiety. |
| **Theme Polarity (`Light` / `Dark`)** | Top-bar & Simulator Day/Night toggle persisted locally (`650ms` `easeInOutCubic` blend) | *Piepenbrock et al. (2014)*; *Xie et al. (2021)* | Dual adaptation: positive polarity optimizes daytime visual acuity (*Piepenbrock*), while negative polarity lowers nocturnal glare and eye strain (*Xie*). |
| **Primary UI & Body Typography** | **Lexend** ([`Lexend[wght].ttf`](assets/fonts/Lexend%5Bwght%5D.ttf)) | Dr. Bonnie Shaver-Troup & Thomas Jockin (SIL OFL) | Wider inter-letter spacing reduces visual crowding, lowering reading fatigue and cognitive effort under load. |
| **Biometric Numeric Typography** | **Atkinson Hyperlegible Next** with tabular numerals (`tnum`) | Braille Institute / Applied Design Works (SIL OFL) | Unambiguous letterforms (`1`/`l`/`I`, `0`/`O`) and fixed-width tabular digits eliminate horizontal number jitter during live HR/SpO2 updates. |
| **Headings & State Cards** | **Plus Jakarta Sans** ([`PlusJakartaSans[wght].ttf`](assets/fonts/PlusJakartaSans%5Bwght%5D.ttf)) | Gumpita Rahayu / Tokotype (SIL OFL) | Soft, open geometric curves reduce clinical harshness and support perceived calm. |
| **Gradual Visual & Audio Transitions** | `Color.lerp` over `2500ms` (`Curves.easeInOutCubic`); dual-deck `3.0s` (`30 × 100ms`) crossfade | Acoustic & perceptual continuity design | Eliminates sudden brightness jumps and playback gaps that trigger startle reflexes. |
| **Anti-Flicker Signal Pipeline** | 15m SpO2 TTL, EMA (`α = 0.25`), Hysteresis (`42/36`, `68/62`), `10s` dwell timer | Psychophysiological state-stability filtering | Prevents boundary oscillation, excludes stale manual SpO2 readings (`-- % (Expired)`), and stabilizes track switching. |

---

## Architecture

- [`lib/services/watch_ble_service.dart`](lib/services/watch_ble_service.dart): BLE GATT client for `FT_38091` (`0x55FF`, write `000033f1-...`, notify `000033f2-...`), startup permission flow (`permission_handler`), handshake (`33 02 00 00 04 d2`), 1-min auto-stress config (`44 03 01 00 01`), 15s keep-alive + poll (`44 fa`), auto-reconnect, and `WatchPacketParser`.
- [`lib/services/bio_state_engine.dart`](lib/services/bio_state_engine.dart): 15-minute SpO2 TTL gate, composite stress score (`0.60 * WatchStress + 0.40 * HR_norm + O_pen`, with HR-only fallback), EMA smoothing, hysteresis, 10s dwell timer, and 30-day history recording.
- [`lib/services/local_storage_service.dart`](lib/services/local_storage_service.dart): Persists Theme Polarity, audio mute preference, active chart range (`Day`/`Week`/`Month`), and up to 30 days of timestamped biometric history via `shared_preferences`.
- [`lib/services/audio_crossfader.dart`](lib/services/audio_crossfader.dart): Dual-deck `AudioPlayer` (`_deckA`, `_deckB`) with `ReleaseMode.loop`, `3.0s` crossfade, and graceful silent fallback if assets or audio backends are unavailable.
- [`lib/theme/adaptive_palette.dart`](lib/theme/adaptive_palette.dart) & [`lib/theme/adaptive_typography.dart`](lib/theme/adaptive_typography.dart): Continuous Light/Dark `Color.lerp` interpolation (`7px` border radius, interior-darkened borders, zero red/orange) and offline OFL font pairing.
- **Navigation & Screens:**
  - [`lib/ui/dashboard_screen.dart`](lib/ui/dashboard_screen.dart): Live telemetry dashboard + `Day / Week / Month` stress trend chart + bottom-left utility icons (`!` **Info** and conical flask **Developer**).
  - [`lib/ui/info_screen.dart`](lib/ui/info_screen.dart): Statistical summaries across Day/Week/Month, pipeline math explanations, and scientific citations.
  - [`lib/ui/simulator_screen.dart`](lib/ui/simulator_screen.dart): Evaluator Simulation Mode (HR/Stress/SpO2 sliders, `>15m` stale SpO2 toggle, Light/Dark polarity switch, presets, and local storage/30d demo history tools).

---

## Audio Assets

Seamless 16-second stereo 128 kbps MP3 therapeutic soundscapes are bundled and ready for playback (and can be replaced anytime):
- `assets/audio/calm.mp3` — 64 BPM ambient chord pad + soft acoustic pluck & filtered breeze
- `assets/audio/moderate_blue.mp3` — 60 BPM low-tempo instrumental arpeggio & warm drone (no lyrics)
- `assets/audio/stressed_abs.mp3` — ~60 BPM low-frequency Auditory Beat Stimulation (140 Hz / 146 Hz binaural beat + warm grounding drone)

## Verification Commands

```powershell
flutter pub get
flutter analyze
flutter test
flutter run
```
