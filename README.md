# Vigil

Vigil is a movable HUD for Mage, Rogue, Druid, Warrior, and Paladin on WoW Forever. It loads no HUD on other classes. RogueHUD provides the foundation. Vigil includes Rogue poisons and cues, form-aware Druid resources and a shift counter, and prediction overlays.

Place the folder at `Interface/AddOns/Vigil`, then enable Vigil on a supported character. Open settings with `/vigil`, `/vhud`, the minimap button, or **Options > AddOns > Vigil**.

The settings window has searchable controls, live HUD updates, and a preview toggle in its header. Drag its title bar to move it or its lower-right corner to resize it. Window placement, size, and the Vigil Amber or Auto Class accent choice are shared across characters.

Open Vigil Cooldown Settings with `/vigilcdm` or the **Cooldown Manager** button next to **Preview HUD**.

By default, each HUD sits 250 pixels below screen center, shows a 20-pixel health bar and a 20-pixel main resource bar, and places the castbar above the HUD. Existing Vigil profiles receive these values once; later edits are preserved.

The health bar shows predicted incoming healing after heal absorbs. On Mage, Druid, and Paladin, the mana bar shades the amount an active cast or channel is expected to spend. The Druid overlay follows mana between the primary and secondary bars as forms change. Use the Bars page to customize each prediction’s toggle and color for the active HUD profile. Preview HUD shows sample overlays.

Vigil Cooldown Settings starts from Blizzard's factory Essential and Utility categories and order. Click an icon to pick it up, or hold and drag it. Releasing over an editable row places it; releasing elsewhere keeps it on the pointer for a later click. Escape or an outside click cancels. The `+` on each Essential and Utility header opens a searchable spell picker with a single-ID input. Dragging from the spellbook also adds a copy. Right-click an icon to choose cooldown or aura tracking; auras can use a separate spell ID, unit, buff/debuff type, and caster filter. Aura tracking uses the configured aura spell ID to identify the aura; Frost Nova, Polymorph, and known class rank families accept their listed ranks. **Caster: mine** uses the game's player filter (including player-controlled sources); **Caster: any** tracks all casters. On clients with restricted aura data, **Hide** and **Keep dim slot** use Blizzard's native aura display for presence and timers. Essential icons form one centered row in editor order at the chosen size and gap, even in combat. The row does not wrap or shrink; it may extend beyond the HUD width. **When absent: Hide** removes an inactive aura without leaving a slot, and the visible row recenters. **Keep dim slot** leaves a dim icon in its editor position and draws the active aura over it. A bar containing only hidden auras keeps its vertical space in the HUD stack. Target, focus, player, and pet aura icons have separate border colors, each black by default. The HUD preview uses sample icons. The second tab shows Blizzard's tracked buffs, bars, and items for context, plus Vigil's Not Displayed row. Cooldown presets are shared by class, while each character chooses its active preset. Blizzard Baseline is read-only; Save from it prompts for a new preset name. Save on a custom preset overwrites that preset, and Cancel discards the draft. The preset menu can copy, rename, delete, or import a legacy cooldown arrangement from a HUD profile. Presets store spell arrangements only, so HUD settings and Blizzard's saved layout are unchanged. Rogue and Druid use known-spell catalogues if game data cannot be read. Hiding Blizzard's cooldown frames is configurable and enabled by default; Vigil restores the prior display setting when disabled or at logout. Existing HUD addons can remain enabled, so their frames may overlap Vigil.

**When absent: Show** displays a full-bright reminder when the tracked aura is absent and closes its slot while the aura is active. With **Timer Alert** enabled, the icon also appears at the configured threshold and keeps the selected effect through expiration. The effect clears when the aura is applied or refreshed above the threshold. The icon stays hidden if the configured unit is missing. On supported clients, **Show** uses Blizzard’s native aura display for Essential player buffs in combat. Other trackers use the aura data Vigil can read. If presence is unavailable on that path, the icon appears without an effect. A detected aura with unavailable timing stays hidden.

In the tracking details for an **Essential** aura, check **Action Glow** to give its HUD icon an animated gold border while the aura is active. A dim slot has no glow while the aura is absent. With **When absent: Show**, the standalone **Action Glow** checkbox is hidden and its saved value is retained. The preset remembers the checkbox if you move the entry or switch tracking modes, and restores it when the entry returns to Essential aura tracking.

Check **Timer Alert** in the same tracking details to warn as an Essential aura approaches expiration. The alert is off by default. Set **Seconds remaining** to a positive value (decimals are accepted) and choose **Border** for a red outline or **Action Glow** for the animated gold effect. The initial choices are 2 seconds and Border. The alert takes precedence over the full-duration Action Glow while enabled. The preset saves the alert settings, including when the entry moves out of Essential aura tracking. For **Hide** and **Keep dim slot**, Blizzard’s aura timer controls the alert when a native duration-text binding is available, including for auras with private timing. If the binding cannot initialize, Vigil uses addon-readable expiration data or a usable duration object when available. The native icon and countdown still display when neither path can show the alert. Essential player buffs using **Show** can also use the native duration binding to enter the alert window when timing is private.

## Profiles

Profiles are separate by class. On a Rogue, paste a `RHUD1:` export code in Vigil's Profiles page to import one RogueHUD profile. On a Mage, paste a `MHUD1:` code to import one MageHUD profile. Import additional profiles one code at a time. Vigil exports `VIG1:<CLASS>:` codes, which can be imported on the matching class. The old addons' saved variables are not modified.

## Mage

To track Frost Nova on the current target, configure an Essential entry as an aura with Frost Nova's aura spell ID, **Unit: target**, and **Aura type: debuff**. Choose **Caster: any** to include Frost Nova applied by another Mage. The aura icon shows a timer when duration data is available and follows its **When absent** setting. A Frost Nova entry configured as a cooldown continues to show the spell cooldown instead.

The enabled-by-default Clearcasting alert turns the mana bar cyan and adds a yellow pixel glow inside the GCD border while the Clearcasting proc is active. The Bars page toggle controls both cues, and the sample HUD preview displays them. Arcane Concentration (11213) grants the proc; Vigil watches the Clearcasting buff (12536) and falls back to the cost of a normally costly damage spell when combat protects aura data.

The separate, enabled-by-default Missile Barrage alert shows two mirrored Arcane Missiles overlays at screen center, 200 pixels to either side. On WoW Forever, the native aura slot watches both Missile Barrage buff IDs (400589 and 1326083), so the overlays also show when Clearcasting is active. Clients without native aura slots fall back to checking the buff directly and comparing spell costs when combat protects it. The sample HUD preview shows the overlays.

## Druid

The main resource bar shows energy in Cat Form, rage in Bear Form, and mana otherwise. A fixed secondary row shows mana in Cat and Bear, background energy in caster and travel forms, and an empty row in Moonkin. The combo row keeps its space outside Cat Form. The shift badge shows how many casts of the current or first learned form the player's mana can afford, with Shifting Power information when known.

Druid has four overlaid Essential bars for caster, Moonkin, Cat, and Bear. Only the current form's bar is visible, including during combat; Travel and Aquatic show none. Each Essential bar is a single centered row at the chosen icon size; it can extend past the HUD width. Utility rows grow downward. Feral Charge stays in Utility, showing the Cat version in Cat Form and the Bear version otherwise. Form-specific spells appear only in their applicable Essential bars, while Faerie Fire appears in all four. Cat, Bear, and Moonkin cues decorate matching cooldown icons with text, aura progress, and warning borders. Target debuff icons use a native aura countdown when combat hides expiration values. Resource marks remain on the main bar. Clearcasting turns that bar cyan and adds a yellow pixel glow inside the GCD border in every form. The Clearcasting alert toggle controls both cues, and the sample HUD preview displays them. When the client restricts Clearcasting aura data, Vigil detects the proc from the cost of a normally costly spell. Where combat values are protected, Vigil avoids making Lua decisions from secret values.

## Warrior

The Warrior HUD shows rage, health, a global cooldown border on the rage bar, a castbar, and swing timers. With swing timers enabled, the main-hand timer is always visible. The off-hand timer appears once the Warrior has learned Dual Wield and equipped an off-hand weapon. A shield, empty slot, or held non-weapon uses the single-timer layout.

Battle, Defensive, and Berserker Stance each have an Essential row. The HUD switches rows with the active stance, including in combat. All three rows use the same cooldown preset, and Utility is shared. Abilities with known stance restrictions appear in their applicable Essential rows. Use the Cooldown Manager to change the entries or configure a Warrior aura. Warrior HUD profiles use `VIG1:WARRIOR:` codes.

## Paladin

The Paladin HUD includes mana, health, a global cooldown border on the mana bar, a castbar, and editable Essential and Utility cooldown rows. The icon to the left of the HUD shows your selected Paladin aura and disappears when you clear your selection. Use **Active Aura Icon** on the Bars page to hide it. Preview HUD shows Devotion Aura while the setting is enabled. Paladin HUD profiles use `VIG1:PALADIN:` codes.

**Seal Timer** is a thin bar directly under Mana by default. Applying or refreshing a seal fills the bar in that seal's color, then the fill drains from right to left until the seal expires. The empty track stays visible between seals. Use the Bars page to move or hide the timer, change its height, or customize each seal's color. Preview HUD shows a half-full Seal of Righteousness timer.

Enable **Seal Timer Action Glow** to pulse a gold outline around the timer as your seal runs out. **Glow Threshold (seconds)** defaults to 2 and accepts decimals. Preview HUD shows the outline whenever the glow setting is enabled.

## License and credit

Vigil adapts RogueHUD and MageHUD source, copyright 2026 beemerwt, under [Apache License 2.0](LICENSE). Bundled Inter fonts retain the [SIL Open Font License 1.1](Media/Fonts/LICENSE-Inter-OFL.txt).
Bundled LibCustomGlow retains its [MIT license](Libs/LibCustomGlow-1.0/LICENSE). Bundled LibStub is public domain.

Druid behavior and the spell catalogue were informed by ForeverCatLitter (Miao Litter), copyright 2026 Elspeth and contributors, GPL-2.0-only. Vigil does not bundle ForeverCatLitter source or media. If you build upon ForeverCatLitter's source, retain its license and attribution and let its author know.
