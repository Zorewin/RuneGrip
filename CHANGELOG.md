# RuneGrip 1.0.8

**RuneGrip 1.0.8 for WoW Forever adds separate controller layouts for dual spec.** Your current bindings carry over.

### Dual spec

- Activate Secondary in the Talents window and RuneGrip copies your current layout once. Change the buttons you need, then switch back to Primary to get your original bars. Previewing a talent tab leaves your bars alone.
- Each spec remembers its own buttons, modifier layers, form and stance overrides, empty slots and import backup. Both specs share your HUD settings, controller options and named profiles.
- The editor and `/rg status` show the active spec. If you switch specs while previewing an import, preview it again before applying.
- Fixed cases where bumper shortcuts stopped working after a switch or a newly learned spell appeared in an empty slot. Bank, quest and NPC conversation prompts keep their controller buttons after switching.

### Optional LB targeting

Turn on **LB clears enemy first** in `/rg options` to clear an enemy with one tap, even with a friendly nearby. Tap again to target a friendly. This starts off and only applies when LB alone is bound to **Next friendly**. Held shortcuts and custom LB actions keep their usual behaviour.

### Healing and combat controls

- All four Forever ranks of **Penance** now heal the ally selected by the raid cursor when you bind the spell directly with **Aim Auto**. Turn the cursor off to use your current target, including an enemy.
- If combat starts while you're typing in Blizzard chat, RuneGrip restores your combat buttons and leaves the message intact.
- If full bags interrupt auto-loot and the loot window alone has controller focus, entering combat now restores your combat buttons. The loot window may stay open. You can finish looting after the fight.

# RuneGrip 1.0.3

**RuneGrip 1.0.3 for WoW Forever improves raid cursor navigation and keeps linked macros up to date.** Your existing layouts carry over.

### Raid cursor

- Fixed a case where pressing a visible arrow could fire a spell from another layer. The D-pad and face buttons now follow confirmed modifier presses while the raid cursor is active.
- The green outline moves as soon as you select a party member. If the selected slot disappears from the roster, RuneGrip asks you to choose again instead of selecting yourself.
- Cure Poison and Remove Curse keep their original direct targeting. RuneGrip now recognises more dispels by spell ID, including Abolish Poison, Abolish Disease and Remove Lesser Curse, even when WoW's helpful-spell check misses them.
- Use `/rg trace` to see which target RuneGrip requests for your next direct spell within 60 seconds.

### Macros

- Edit a linked macro in WoW and the changes follow every linked button. The editor tooltips show the current text.
- Existing and newly imported Controller Forever macros link automatically when one WoW macro matches both the name and the text.
- **Same name, different text?** Type `/rg links` out of combat. Hover over **Link WoW macro** to compare both versions. Click it or press **R3** to follow the WoW version, or choose **Keep copy** to keep the imported text.
- If a linked macro disappears or RuneGrip can no longer identify it, the button stops running and shows **Needs relinking**. Select the slot and choose the correct entry under **Macros**.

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
