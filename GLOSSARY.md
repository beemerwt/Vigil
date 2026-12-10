# Vigil

Vigil displays cooldowns and auras in the World of Warcraft HUD.

## Language

**HUD profile**

A named set of class-specific HUD settings. Changes to those settings are saved to the active profile for that class.

**Global settings profile**

The set of Vigil settings shared by all characters on the account.

**Prediction overlay**

A shaded segment on the player’s health or mana bar. On health it shows expected incoming healing after heal absorbs. On mana it shows the expected cost of the current cast or the remaining cost of a channel.

**Entry spell ID**

The spell or talent ID that identifies a cooldown editor entry. For Missile Barrage, the entry spell ID is the talent ID `400588`.

**Aura spell ID**

The spell ID of the buff or debuff an aura entry tracks. The Missile Barrage proc uses aura spell ID `400589`.

**Action Glow**

An optional highlight around a tracked aura icon in Vigil’s Essential spell bar.

**Timer Alert**

An optional visual warning on an Essential aura icon when its remaining duration reaches the player’s threshold. With **When absent: Show**, the warning also appears while the aura is absent.

**Essential row**

The HUD row for cooldown and aura entries in the Essential category. For classes with form- or stance-dependent Essential rows, the active form or stance determines which row is visible.

**Selected Paladin aura**

The aura a Paladin has activated on their own character. A Paladin can benefit from another Paladin’s aura while having no aura of their own selected.
