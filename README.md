# G604 Mapper

An Omarchy shell plugin for remapping every control on a **Logitech G604** from the bar. It writes straight into the mouse's onboard memory, so your layout follows the mouse over the Lightspeed receiver, over Bluetooth, and onto other computers, with nothing running in the background.

<p align="center">
  <img src="preview.png" alt="The G604 Mapper panel: profile and DPI stages, a 3D schematic of the mouse, every control with its current action, and the action picker" width="520">
  <img src="docs/rotate.gif" alt="The schematic turning from the top view to the left side, where the thumb keys come into view" width="300">
</p>

<p align="center"><sub>The panel in the Omarchy theme, and the schematic turning to show the thumb keys. It follows your theme's colours.</sub></p>

- A schematic of the mouse plus a list of all 13 controls: left, right, wheel click, wheel tilt left and right, DPI up and down, and thumb keys G4–G9. The schematic is a 3D wireframe of the shell: drag it to rotate the mouse from its top view round to its left side, where the thumb keys sit as they do in your hand (drag up or down to tilt it). Let go and it springs to the nearer view.
- Assign mouse buttons, key combos (presets, or record your own), media keys, DPI up/down/cycle/shift, profile switching, G-Shift, scroll directions, or turn a control off.
- Edits are staged first and marked in the bar until you choose **Write to mouse**. **Revert** throws them away.
- Switch between the five onboard profiles and pick the active DPI stage.
- Shows whether the mouse is on Lightspeed or Bluetooth, and picks it up again when you switch.
- Follows your Omarchy theme (accent, foreground, fonts, corner rounding), transparent bars, horizontal and vertical bars, reduced motion, and right-to-left languages.

## Dependencies

| Need | Why |
|------|-----|
| Omarchy 4.5 or newer | Runs inside `omarchy-shell` as a service plus a bar widget |
| [`libratbag`](https://github.com/libratbag/libratbag) (`ratbagd`) | Reads and writes the G604's onboard profiles over HID++ 2.0 |
| `busctl` (systemd) and `python3` | Both ship with Omarchy; the bridge uses only the Python standard library |

Install libratbag from the Arch repositories:

```bash
omarchy pkg add libratbag
```

`ratbagd` starts on demand through D-Bus, so there is nothing to enable. If libratbag is missing, the panel offers to install it for you in a terminal.

## Install

From a git checkout:

```bash
omarchy plugin add https://github.com/livendie/omarchy-g604-mapper --enable
```

Or copy this folder to `~/.config/omarchy/plugins/io.github.livendie.g604-mapper/` and enable it:

```bash
omarchy plugin enable io.github.livendie.g604-mapper
```

It lands in the right-hand section of the bar. To move it:

```bash
omarchy bar move io.github.livendie.g604-mapper --section tray
```

## Usage

| On the bar icon | Does |
|-----------------|------|
| Left click | Opens the panel |
| Right click | Switches the mouse to its next onboard profile |
| Middle click | Re-reads the mouse |

In the panel, pick a control on the schematic or in the list, choose a category, then an action. Changed controls get an accent dot. Choose **Write to mouse** (or press <kbd>W</kbd>) to save them to the profile you're editing.

| Key | In the panel |
|-----|--------------|
| <kbd>↑</kbd> <kbd>↓</kbd> / <kbd>j</kbd> <kbd>k</kbd> | Move between controls, or between categories while choosing an action |
| <kbd>→</kbd> / <kbd>Enter</kbd> | Go to the actions; <kbd>Enter</kbd> assigns the highlighted one |
| <kbd>←</kbd> | Back to the controls |
| <kbd>R</kbd> | Record a key combination for the selected control |
| <kbd>V</kbd> | Turn the schematic between the top and left-side views |
| <kbd>X</kbd> / <kbd>Delete</kbd> | Turn the selected control off |
| <kbd>1</kbd>–<kbd>5</kbd> | Edit that onboard profile |
| <kbd>W</kbd> / <kbd>U</kbd> | Write edits to the mouse / revert them |
| <kbd>Esc</kbd> | Close (cancels recording first) |

To open it from a keybinding:

```bash
omarchy-shell io.github.livendie.g604-mapper toggle
```

### Notes

- Profile buttons choose which profile you edit; the dot marks the one the mouse is running. A warning appears when you edit any other profile, since its changes don't take effect until it becomes active. Right-click an enabled profile, or use **Make active**, to switch the mouse to it.
- libratbag 0.18 can report a G604's active profile one slot too high (its `INDEX_OFFSET` quirk), for example naming a profile that's turned off on the mouse. The panel works out which profile is really in use: the slot below a disabled "active" one if that slot is enabled, otherwise the first enabled profile.
- Key combinations are stored as key-plus-modifier mappings, which the mouse sends as if from a keyboard. Hyprland's own bindings, such as <kbd>Super</kbd>+<kbd>W</kbd>, can fire while you record. Use the presets for those.
- Over Bluetooth, hold the button under the mouse to pair. The panel shows the link and re-reads the mouse when it switches.
- Assignments live on the mouse. Removing this plugin leaves them as they are; reset them with Logitech G HUB, or set them back here before removing.

## How it works

`Service.qml` loads once per shell and keeps the mouse state and staged edits that every monitor's bar widget shares. It runs `g604ctl`, a small standard-library Python bridge that talks to `org.freedesktop.ratbag1` through `busctl` and answers in JSON. The bridge never invokes a shell. It checks every object path and value against strict patterns and ranges before calling the bus, and it calls `Device.Commit` only after every mapping is set. The widget reaches its service only through `bar.shell.serviceFor()` for its own plugin id, never through host or other-plugin internals.

No network access, no root privileges, no sudoers rules and no PID files. The panel's install button runs `omarchy-pkg-add libratbag` in a visible terminal, where pacman asks for your password itself.

## Where the 3D model comes from

The schematic's shape is measured, not drawn by eye. The G604-only photos in [TechPowerUp's review](https://www.techpowerup.com/review/logitech-g604/3.html) (the left, right, front and back shots, plus the underside on the [feet page](https://www.techpowerup.com/review/logitech-g604/2.html)) were cut out against their white backgrounds and traced, then scaled to the review's caliper measurements: 129.6 mm long and 43.8 mm high.

- **Height profile:** both side photos. They agree to about 1 mm.
- **Footprint and thumb wing:** the underside, about 82 mm across.
- **Wheel line:** the front photo.
- **Cross-section:** the back photo gives its character: a steep left wall, a raised thumb rest, and a right side that overhangs its base.

Only the resulting numbers live in `Geometry.js`; no photo is included.

## Tests

```bash
python3 -I tests/test_g604ctl.py
node tests/test_js.cjs   # optional: needs Node.js
```

The Python tests run the bridge against a fake `busctl` that serves a G604-shaped ratbagd, checking parsing, link detection, the exact write calls, and the rejection of malformed input. The Node tests cover key-combo encoding, labels, and the 3D model's geometry and projection.

## Removal

```bash
omarchy plugin remove io.github.livendie.g604-mapper
```

That takes the widget off the bar and deletes the plugin folder. libratbag stays installed. To remove it as well:

```bash
sudo pacman -Rns libratbag
```

## License

MIT. See [LICENSE](LICENSE).
