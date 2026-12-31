<img src="RuneGrip.png" width="116" height="116" align="right" alt="RuneGrip controller emblem">

# RuneGrip – Lightweight Controller Action Bars

**Controller action bars for WoW Forever.** Bind your favourite spells, switch full layouts with your form and heal your group while keeping your enemy targeted.

[Download RuneGrip](https://github.com/Zorewin/RuneGrip/releases/latest) · [Setup](#getting-started) · [Controls](#first-five-minutes)

## A note from Zorewin

I’m Zorewin, a senior web developer. My wife and I wanted a lightweight replacement for Controller Forever, so I built RuneGrip for the two of us. After testing it together, we decided to share it.

I build each of my addons to do one thing well. If a feature falls outside the addon’s purpose, I leave it out, even if it would be useful on its own.

I know some people are wary of AI. I’ve found it a great tool. I used **6.3 Astra** with **very high reasoning** to help build RuneGrip. The decisions about how it should feel came from playing the game. One of my favourite examples came from my wife. She wanted to press Arcane Shot and send her pet in with the same button. Now she checks a box.

## Why RuneGrip

I loved playing with [Controller Forever](https://www.curseforge.com/wow/addons/controllerforever). Over time it took on more jobs than I needed. What I wanted was a controller layout that changed with my druid’s forms and let me keep using Blizzard’s familiar windows.

I measured both installations on 22 December 2026. **RuneGrip 1.0.0** comes to **185 KB** and **4,353 lines of Lua**. My copy of **Controller Forever 4.0** came to **101.4 MB** and **286,671 lines of Lua**. Those are uncompressed folder sizes including artwork and fonts, and physical Lua lines including comments and blanks. They don’t measure memory use or frame rate. The projects cover different amounts of the game.

## What you can do

- **Keep separate bars for dual spec.** Activate Secondary in Talents to start with a copy of your current bindings. Change only the buttons you need. Switching back to Primary restores its layout, including forms, stances and modifier layers. The editor and `/rg status` show which spec is active. Both specs share HUD settings, controller options and named profiles.
- **Change the whole layout when you shapeshift.** Put a heal on A in Caster Form. Bear inherits it until you put Maul there. Clear Maul to get the heal back. Prowl inherits Cat before Caster. Rogue Stealth and Warrior stances get their own layouts too.
- **Bind the buttons you actually use.** Reassign A, B, X, Y, the D-pad and both stick clicks. Use LT, RT, both triggers, either held bumper or both bumpers together. Bind Start and Select with triggers while keeping their normal Blizzard shortcuts.
- **Tap to target, hold for more buttons.** LB cycles friendly targets. Enable **LB clears enemy first** in `/rg options` to clear an enemy on the first tap and select a friendly on the next. This starts off and applies only to **Next friendly** on LB alone. RB interacts or loots when the game offers it, including eligible corpses in combat, and otherwise cycles enemies. Hold LB + RB and move the right stick vertically to zoom.
- **Heal while keeping an enemy targeted.** Move a green outline through party or raid frames, including your own row. Choose the D-pad or face buttons and pick which layers navigate. Helpful spells go to the selected ally.
- **Drag, drop and swap.** Move spells, macros, usable items and collected mounts between slots. Direct spell bindings follow your highest learned rank. Ground spells can cast at the cursor. Set Aim to Cursor for one the automatic list misses.
- **Keep the HUD readable.** Move and scale the two button clusters, adjust the editor separately and see press flashes, cooldown numbers, range colours and resource warnings.
- **Use a wheel without turning the camera.** Pick quest tools, consumables, emotes or Quick Chat with the right stick or D-pad. See what a consumable does in the centre. Press A to confirm or B to cancel. Quick Chat sends immediately on confirmation.
- **Keep one button for health and one for mana.** The icons follow the strongest eligible potions in your bags. A ready Healthstone takes priority. Newly acquired items can take until combat ends to appear.
- **Make room for everyday actions.** Bind jump, autorun, interact, bags, character, map, professions, trade and more. Teach RuneGrip up to four rear grip keys through Steam Input. There’s also a trackpad cursor option.
- **Take a layout to your next character.** Save named profiles and share everyday bindings with new characters while keeping class spells separate.
- **Choose the extras.** Pet attack on selected offensive face buttons, selling grey junk and repairing with your own gold all start off. Pet attack triggers on the press, so your pet can engage even if your shot is on cooldown.

## Switching from Controller Forever

You can bring your bindings with you and carry on playing without rebuilding your bars.

1. In Controller Forever, choose **Export Binds** and copy the whole code starting with `CF2!`. Keep a copy, then disable Controller Forever and its modules.
2. On the same character, click the **RuneGrip minimap button** and open the **Import** tab in the RuneGrip window. You can also type `/rg import`.
3. Paste your code and click **Preview**. Check the actions and any macro commands, then click **Apply bindings** to start playing with your layout.

If RuneGrip cannot import a binding, **Preview** lists the button and the reason. You can still apply the compatible bindings. Existing assignments on skipped buttons stay in place. Check the **Import** tab afterwards for a summary, or click **Restore previous** to undo the import. Each spec has its own import backup. If you switch specs before applying, preview the code again on the spec you want to change.

## Keeping macros up to date

Bind a macro from the **Macros** tab or drag it from WoW. Edit its message in WoW and every linked button follows the change. The editor shows whether the button uses an account macro, a character macro or a standalone copy.

RuneGrip checks existing layouts and new Controller Forever imports. It links a copy automatically when a single WoW macro matches its name and text. If the name matches but the text differs, type `/rg links` out of combat. Hover over **Link WoW macro** to compare the messages. Click it or press **R3** to follow the WoW version, or choose **Keep copy** to keep the imported text. Closing the window leaves unreviewed copies active.

For duplicate names or a button marked **Needs relinking**, select the slot and choose the correct entry from **Macros**. The list identifies account and character macros separately.

## Getting started

1. Enable Blizzard’s Gamepad UI in **WoW Forever**. RuneGrip waits if Controller Forever is also loaded.
2. Click the **RuneGrip minimap button** for bindings. Right-click for Options or drag it around the rim. You can hide it with **Show minimap button** and bring it back with `/rg options`.
3. Out of combat, choose a form, a layer and a button. Drop a spell on it or pick from the list. Right-click a HUD slot to edit it directly. Shift-drag to move the HUD.

**This release is for WoW Forever only.**

**Manual install.** Download **RuneGrip-1.0.8.zip** from Releases. Extract it into `_forever_/Interface/AddOns/`. Check that `RuneGrip/RuneGrip.toc` is directly inside AddOns, then restart the game. GitHub’s automatic source archives include repository files and use a different folder name.

## First five minutes

| Starter control | What it does |
| --- | --- |
| LT + Select | Open the binding editor |
| L3 / R3 | Autorun / toggle raid cursor |
| LT + RT + Left / Right | Health / mana |
| LT + RT + Up / Down | Bags / character |
| LT + RT + A / B / X / Y | Emotes / quest tools / consumables / map |
| LB / RB in a wheel | Previous / next page |

In the editor, left and right select a slot. Up and down select an entry. A assigns it, X clears the override, Y changes the list and B closes the editor. L3 switches between Bindings and Options.

**Rear grips.** In Steam Input, assign a different unused keyboard key to each rear button. In Options, click Back 1 through Back 4 and press the matching grip. The four keys map to L4, R4, L5 and R5.

**Raid cursor.** With the cursor active, a visible arrow moves the green outline. To cast a spell on that button, choose a layer where the arrow is absent. For example, with arrows set to **Alone**, you can put Remove Curse on **RT + Left**. With **All** selected, use a button outside the arrow cluster. Direct heals and cleanses set to **Aim Auto** or **Aim Ally** use the selected ally. With **Penance** set to **Aim Auto**, turn the raid cursor off when you want to attack an enemy. If a selected party slot disappears, choose an ally again.

**Combat during chat or auto-loot.** If combat starts while you're typing in Blizzard chat, RuneGrip restores your combat buttons. You can finish the message on your keyboard. The same handoff applies when full bags interrupt auto-loot and only the loot window has controller focus. Wait until combat ends to select the remaining loot.

**Ping.** To put Blizzard’s ping system on the right stick, choose **Bindings → Alone → R3 → Actions → Ping**. Tap to ping or hold for the wheel. If you use the starter layout, move Raid cursor to another button or layer first. Assigning Ping to LB or RB keeps the hold layer and gives you a tap ping.

**Pet commands.** Choose **Pet attack**, **Pet follow** or **Pet passive** under **Actions** to keep a command on the same button across pet changes. You can assign these before summoning your pet. The importer also recognises these commands on their own in Controller Forever exports.

**Pet bar.** In the **Pet** tab, choose any of the ten numbered positions. The button follows that position when you rearrange the pet bar or summon another pet. For example, if slot 4 changes from Bite to Firebolt, the button changes with it. Pet orders and slots stay with the character when saving a shared default.

**Send your pet with an offensive spell.** In Options, tick individual buttons or All. On a controller, press R3 to choose, toggle face buttons or use LT for all, then press R3 again. Named profiles remember your choices. Shared defaults leave this setting off for new characters.

| Command | What it does |
| --- | --- |
| `/rg` or `/runegrip` | Toggle the editor |
| `/rg options` | Adjust size, position, minimap button, rear grips and other settings |
| `/rg save NAME` / `/rg load NAME` / `/rg list` | Manage this character’s profiles |
| `/rg default` / `/rg apply` | Save a shared layout / apply it to this character |
| `/rg off` / `/rg on` | Release the controls and show native bars / resume |
| `/rg links` | Review imported copies that differ from WoW macros |
| `/rg trace` | Show the target requested for the next direct spell within 60 seconds |
| `/rg status` | Check the active spec, bindings and which window has controller focus |
| `/rg rank Arcane Shot` | Check the next reported cast against the spellbook |

## Feedback

[Open an issue](https://github.com/Zorewin/RuneGrip/issues) with your game version, class, form or stance, controller and exact button sequence. Include whether you were in combat. Remove private chat and character details from screenshots.

Free to download and use. © 2026 Zorewin. All rights reserved.
