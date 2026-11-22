# Razer Naga V2 Pro with Casters of Azeroth

Source text for the manual. Casters of Azeroth by DinX.

## 1. Pick the plate in the add-on

`/coa` > **Razer Naga** > **Side plate**: None, 12 buttons, 6 buttons or 2 buttons.
The Naga bar, its keys and its pages change at once (after combat if you are fighting).
Unlock the frames (General) to drag the bar. Drag spells onto it like any action bar.

## 2. Keys Synapse should send per plate

Keep Synapse's defaults. As your thumb sees the plate:

| Plate | Row 1 | Row 2 | Row 3 |
|---|---|---|---|
| 12 buttons (3 x 4) | 1 2 3 4 | 5 6 7 8 | 9 0 - = |
| 6 buttons (2 x 3) | 1 2 3 | 4 5 6 | |
| 2 buttons | Mouse button 4, Mouse button 5 | | |

Each button sends exactly one key. Do not map a button to a macro or a key sequence.

Note: the keyboard keys 1 to = and the Naga send the same keys. While the Naga bar
is on, those keys press the Naga bar, not your main action bar. The add-on tells you
in chat which keys it takes over; turn the Naga bar off and they go back.

## 3. Hypershift: Shift, Ctrl and Alt pages

In Synapse, set a Hypershift layer where each button sends **Shift + the same key**
(for example Shift + 7). Add more layers with **Ctrl +** and **Alt +** the same key if you want.

In the add-on, **Shift, Ctrl and Alt: extra pages** must be on. Then:

- no modifier = page 1
- Shift = page 2
- Ctrl = page 3
- Alt = page 4

The labels on the Naga bar show the page you are on (S7, C7, A7).

## 4. Let Synapse switch to the WoW profile by itself

In Synapse, open the profile for WoW and link it to the game:
**Linked program: Wow.exe** (the WoW Forever client's executable).
Synapse then switches to this profile when the game window is active and back when you leave it.

## 5. Turn off repeat and turbo

For every button in the WoW profile: **Turbo off**, and no key repeat.
One press must send one key, once.

## 6. Never use multi-key macros

Do **not** use Synapse macros that send more than one key per press,
and no timed sequences. One press = one action. Anything else can count as
automation and put your account at risk of a ban. Casters of Azeroth itself
never casts anything for you: it only shows which key to press.

## 7. Check the setup with /coa naga

Type `/coa naga` (or the **Naga test screen** button in the settings). You see the grid of your plate.

- Press each Naga button: its cell lights up and shows the key that arrived (with Shift, Ctrl or Alt)
  and what it does now (the spell on the Naga bar, a Blizzard key binding, or "nothing").
- Mouse buttons 4 and 5: click them over the test window.
- A **red** cell: that key also has a Blizzard key binding. The Naga bar wins while it is on.
- **Not on the plate**: a key arrived that does not belong to your plate. Check Synapse's mapping for that button.
- Your keys keep working while the screen is open; it never casts anything. Esc or X closes it.

## 8. The rotation helper

When the suggested spell is on the Naga bar, the hint shows its Naga key big under the icon
(for example `7` or `Shift 7`) and that Naga button glows.
