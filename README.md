# Bufferino

Bufferino helps Paladins in **World of Warcraft: Forever** find nearby friendly players and give them a useful blessing. **One key handles both selection and casting.** No manual targeting or player-created macros are required.

**Version 0.1.12 · Interface 16001 · Paladin only for now**

The one-key workflow has been tested successfully in-game with friendly player cycling. Each cast requires a keypress, and some players take two presses to buff.

## Installation

1. Download and extract the addon ZIP, or clone the repository into a folder named `Bufferino`.
2. Place that folder in `World of Warcraft/_forever_/Interface/AddOns/`. Check that the manifest is at `AddOns/Bufferino/Bufferino.toc`.
3. Restart WoW and enable **Bufferino** in the AddOns menu.

## Getting started

1. Log in on a Paladin and type `/bufferino` to open the panel if it's hidden.
2. Click **Enable friendly player nameplates** if the option appears.
3. Click **Bind key** and press an unused key. Escape cancels. Click the displayed key to change it later.
4. Stand near friendly players outside combat and press your key. **If the first press selects someone, press the same key again to buff them.** Keep using that key to move through nearby players.

You can close the panel while buffing. WoW saves the key in your active binding set. You can also change it under **Key Bindings > Bufferino > Cast recommended buff**.

## How targeting works

Bufferino checks your current target, group members, and visible friendly nameplates. With a key assigned, it refreshes recommendations every 0.75 seconds outside combat.

| Situation | What the key does |
| --- | --- |
| Your current target or a group member is eligible | Attempts the recommended blessing directly. |
| Bufferino finds a player by nameplate | Clears your previous target, tries to select the player by exact name, and attempts the blessing if targeting succeeds. |
| Exact targeting fails | Switches to WoW's friendly player cycling. The first press selects someone. The next press buffs them if eligible or cycles to another player. |

**Your current target can change.** Cycling uses WoW's `/targetfriendplayer` command internally and stays active until the next world entry or UI reload. Bufferino checks the newly selected player's class and buffs before preparing a blessing.

## What's available

- **Class priorities.** Open **Priorities** to reorder, enable, or disable Might, Wisdom, Kings, Sanctuary, and Light for each class. Preferences are saved across characters on your account.
- **Blessing checks.** Bufferino follows your priority order to find the first blessing you know that the target lacks. It skips a target if it detects any recognized blessing from you, even one you disabled in settings.
- **Cast readiness.** The assistant checks spell usability, mana, cooldown, and range before preparing a cast. It pauses during combat.
- **Line of sight.** When WoW reports that a player is out of sight, Bufferino immediately looks for another recipient. The blocked player becomes eligible again after eight seconds. Your next keypress performs the prepared action.
- **Movable panel.** Check the selected blessing, cast feedback, and any reported errors.

### Default priorities

Each row runs from highest to lowest priority. Bufferino skips unlearned spells, so a listed option may never be offered on your client.

| Recipient | First | Second | Third | Fourth | Fifth |
| --- | --- | --- | --- | --- | --- |
| Warrior, Rogue | Might | Kings | Sanctuary | Light | Wisdom |
| Hunter, Shaman | Wisdom | Kings | Might | Sanctuary | Light |
| Mage, Warlock, Priest | Wisdom | Kings | Sanctuary | Light | Might |
| Paladin, Druid | Kings | Wisdom | Might | Sanctuary | Light |

For example, a Hunter with Wisdom and Kings from two other Paladins can receive Might from you. If either blessing is yours, Bufferino skips that Hunter.

The first load of 0.1.11 appends previously omitted options after your saved choices. It preserves empty lists and disabled former defaults. Older settings cannot distinguish an omitted option from one you enabled and later disabled, so check **Priorities** after upgrading. Subsequent changes are saved as chosen.

Bufferino only offers normal, single-target blessings. It can recognize Greater Blessings on the target. Paladin Auras stay under your control.

## Lower-level players

Downranking is experimental. When the client exposes the levels and ranks, Bufferino looks for the highest learned rank whose training level is at most 10 levels above the recipient. This is an estimate. The panel shows the rank when a lower one is requested.

If WoW reports “Target is too low level” and the recipient still matches, Bufferino excludes that rank and higher ranks of the same blessing for that player for 60 seconds. **Press the same key again** to try the next recommendation. The retry gets priority for eight seconds and still checks for existing blessings. If no usable rank remains, Bufferino checks the next blessing in your priority list. It never retries a cast without a keypress.

## Commands

| Command | Action |
| --- | --- |
| /bufferino | Show or hide the panel |
| /bufferino toggle | Prepare one recommendation without casting |
| /bufferino settings | Open or close the priority editor |
| /bufferino priorities | Print the saved order for every class |
| /bufferino scan | List visible friendly players for diagnostics |
| /bufferino auras | Inspect the target's visible buffs and their sources |
| /bufferino help | List commands and diagnostic tools |

## Troubleshooting nearby players

Open the panel and click **Enable friendly player nameplates** if offered. This changes WoW's friendly nameplate settings and can affect other addons. If the option keeps returning, check whether a nameplate addon hides friendly players.

Clear your target, stand beside another player outside combat, and run `/bufferino scan`. The report uses the same checks as the cast key. Zero friendly player plates means the scanner found no living, assistable players through nameplates. If a player appears, their row explains whether the next blessing is ready, their buffs are inaccessible, or range is blocking the cast.

## Known limitations and plans

If the game returns an empty buff list or Bufferino cannot determine who supplied a blessing, it skips that player. This can skip genuinely unbuffed players. A partial list can also hide an existing blessing. The scan command is diagnostic only.

Planned work includes verifying spell ranks and buff visibility in Forever, tracking recently buffed players after confirmed casts, and testing nameplate visibility across different UI setups.

## Adding a caster class

Bufferino checks your character's class once at load time. Only Paladin is supported today. Other classes leave the assistant inactive. The target's class determines the priority order within the active caster's settings.

1. Use [Classes/Paladin.lua](Classes/Paladin.lua) as a template. Check the player class token before defining the class's spells and defaults.
2. List spell ranks from lowest to highest. Use optional variants for equivalent buffs that the assistant should recognize but never cast. Give mutually exclusive buffs the same slot name. Leave independent buffs out of the slot table.
3. Add the file to [Bufferino.toc](Bufferino.toc) after Classes.lua and before Buffs.lua. The shared editor uses the class's options, and each caster class has separate saved priorities.
4. Add scenarios for the new class, run the tests, then check spell IDs and buff behavior in-game.

## Running tests

Use Lua 5.1 from the repository root. Each scenario loads a fresh copy of the addon with [mock WoW APIs](tests/mock_wow.lua). No external test framework is required.

~~~sh
lua tests/run.lua                         # All suites
lua tests/run.lua --list                  # Available scenario names
lua tests/run.lua paladin                 # One suite
lua tests/run.lua paladin.own_wisdom_blocks_cast
~~~

You can also run a file directly, for example `lua tests/core_test.lua` or `lua tests/downranking_test.lua retry_lower_rank`. The original `lua tests/assistant_test.lua` command still runs everything.

| Suite | Coverage |
| --- | --- |
| [core](tests/core_test.lua) | Class detection, shared buff slots, settings, bindings and combat |
| [paladin](tests/paladin_test.lua) | Blessing ownership, priority fallback and overwrite protection |
| [scanner](tests/scanner_test.lua) | Nameplates, group discovery, reused tokens and retry delays |
| [casting](tests/casting_test.lua) | Prepared actions, friendly cycling and cast feedback |
| [downranking](tests/downranking_test.lua) | Level thresholds, retry limits and missing rank data |

Add a scenario by defining a named function on the file's `tests` table. For a new suite, create `tests/<suite>_test.lua` following an existing file and register its name in [tests/run.lua](tests/run.lua). The runner exits with code 1 on test failure and 2 when no scenario matches. Live casting still requires in-game verification.

## AI-assisted development

AI was used during development of this addon. Bufferino runs locally using Lua and the game's APIs. It makes no AI service calls and requires no API key.

## License

[MIT](LICENSE)
