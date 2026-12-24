# RuneGrip 1.0.2

**You can now bind Blizzard’s Ping and control your pet without writing macros.**

- **Ping on R3.** Open `/rg` out of combat, select **Bindings → Alone → R3**, then choose **Actions → Ping**. Tap to ping or hold for the ping wheel. LB and RB support tap pings and keep their hold layers.
- **Pet commands.** Choose **Pet attack**, **Pet follow** or **Pet passive** under **Actions**. Each command stays on its button when you change pets or rearrange the pet bar.
- **Pet bar.** The new **Pet** tab lets hunters and warlocks bind any of the ten pet bar slots. The icon, tooltip and cooldown follow the ability in that position when you switch pets or demons.
- **Controller Forever imports.** RuneGrip now recognises standalone `/petattack`, `/petfollow` and `/petpassive` commands in CF2 exports.

Your existing bindings stay in place. If you use the starter layout and want Ping on R3, move **Raid cursor** to a spare button or layer first.

# RuneGrip 1.0.1

**Controller Forever imports now work even when some bindings are unsupported.**

- Preview shows which buttons will be skipped and why. You can apply the rest of the layout in one go.
- RuneGrip keeps existing assignments on skipped buttons. If two entries map to the same button, the first compatible one wins.
- After import, the Import tab shows the totals and lists skipped bindings first. Use **Restore previous** to undo the import.

For example, a Hunter layout with unsupported Pet Attack and Pet Passive macros can now import the other bindings. You can assign those macros manually afterwards.

Damaged codes, codes for another class and exports with no usable bindings still leave your layout unchanged. If a previous import was blocked, try the original `CF2!` code again in `/rg import` outside combat.

# RuneGrip 1.0.0

RuneGrip 1.0.0 is the first public release for WoW Forever.

- Build a complete controller layout for each form or stance and drag spells, items, macros and mounts between buttons.
- Use contextual targeting and looting, a raid healing cursor, radial menus, smart health and mana buttons, and optional pet attack.
- Save profiles and preview compatible Controller Forever CF2 bindings.
- New since beta 25, the draggable minimap button opens Bindings on left-click and Options on right-click. Hide it in Options or restore it with /rg options.

Enable Blizzard’s Gamepad UI and disable Controller Forever before using RuneGrip. Existing RuneGrip bindings carry over. Edit bindings outside combat.
