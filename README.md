# Battle Royale for Black Ops II (Plutonium T6)

A battle royale mode for the multiplayer of Call of Duty: Black Ops II, played on
[Plutonium](https://plutonium.pw/). Up to 18 players choose where to land, look for weapons on the
ground and fight inside a zone that keeps closing. One life each; the last one standing wins.

It is based on **[battleRoyale](https://github.com/Slvr11/battleRoyale)** by **Slvr11**, a mod for
Modern Warfare 3 (TeknoMW3). The original design and many of the rules are theirs; the code is written
from scratch for Black Ops II, with its own HUD, bots and changes. Published with Slvr11's permission.

![Loot on the ground, with the HUD of the mod](docs/img/loot.jpg)

| | |
|---|---|
| ![Deploy map](docs/img/deploy.jpg)<br>Choose where to land | ![Outside the zone](docs/img/outside_zone.jpg)<br>Outside the zone |
| ![Supply drop](docs/img/supply_drop.jpg)<br>Supply drop | ![Map of the ESC menu](docs/img/map.jpg)<br>The zone on the map of the ESC menu |

The screenshots are from a game in Spanish; the mod is also in English.

## Features

- **Deploy map:** click where you want to land during the countdown, and change your mind until it ends.
- **Loot:** 33 weapons in 5 rarities, attachments, perks, ammo, armor, medkits and grenades, with
  markers in the color of the item. Dead players drop everything they carried.
- **Closing zone** in 5 phases, with a tall red wall at its edge that hurts as soon as you go through it. It is
  also drawn on the minimap and on the map of the ESC menu.
- **Supply drops** with armor, a medkit and a legendary weapon.
- **Its own HUD:** zone timer, players alive, kills, health, armor, medkits and alerts.
- **Reduced damage**, so fights last longer than in the normal game.
- **Bots** that loot, heal and run from the zone. Also works with [Bot Warfare](#bots).
- **English and Spanish.** Every player sees the language of their game.
- No XP, ranks or unlocks by default, so your statistics stay as they are.

Tested with Plutonium r5369 (oldstable): whole matches with bots on Raid, Nuketown 2025, Aftermath, Cargo,
Drone and Studio, and the landing points and loot of all 31 maps. The fullest match so far had 2 people
and 16 bots.

## How to play

### Controls

| Action | Keyboard and mouse | Xbox gamepad |
|---|---|---|
| Choose the landing point | Click on the map | Right trigger (aim with the stick) |
| Pick up an item | Use key | X |
| Pick up your planted explosive, or destroy an enemy Trophy System | Use key (hold it next to an item) | X (hold it next to an item) |
| Open a supply drop | Hold the use key | Hold X |
| Use a medkit (+40 health) | Use scorestreak key | D-pad right |
| Open or close the inventory (attachments of the weapon in hand) | Previous scorestreak key | D-pad down |
| Next attachment / drop it, with the inventory open | Next scorestreak key / use key | D-pad up / X |
| Watch another player when dead | Left and right click | LB and RB |

The gamepad buttons are the ones of the default layout. The HUD shows the buttons of the last device used.

You have 125 health and up to 200 armor, which absorbs 75% of the damage. You can carry 2 weapons,
3 medkits, 2 lethal and 2 tactical grenades (only 1 if it is smoke). Each rarity does more damage than the
one below, and a legendary gun hits about as hard as in the normal game.

### Join a server

There is nothing to install. Turn on the option to allow downloads in the game's settings and join:
the game downloads the mod by itself.

### Private match

1. Download `mp_br_v<version>.zip` from the [releases](../../releases).
2. Extract it in `%LOCALAPPDATA%\Plutonium\storage\t6\mods\` (create the `mods` folder if it is not
   there). You should have `...\storage\t6\mods\mp_br\mod.ff`.
3. Open Plutonium T6 multiplayer, go to **Mods** and load **Battle Royale**.
4. Create a private match, choose **Free-for-All** and a map, and start.
5. To play with bots, type `spawnbot 6` in the console (6 is how many) during the countdown of the
   start. Do it before the deploy map opens, because the console does not open on top of it. More in
   [Bots](#bots).

The mod sets the rules of the match (one life, no time or score limit...), so the options of the game
mode do not matter. It needs 2 players to start, and bots count. The friends who join you need the
same version of the mod installed.

To change a [setting](#settings), type it in the console before starting, for example
`set br_lobbytime 15`.

### Dedicated server

First set up a normal server with the
[Plutonium guide](https://plutonium.pw/docs/server/t6/setting-up-a-server/). Then:

1. Extract `mp_br_v<version>.zip` in `%LOCALAPPDATA%\Plutonium\storage\t6\mods\`.
2. Extract `mp_br_server_cfg_v<version>.zip` in `%LOCALAPPDATA%\Plutonium\storage\t6\`. It has
   `br_dedicated.cfg`, an example configuration, and `gamesettings\br.cfg`, the rules of the match.
   If you already have a server configuration, see
   [With your own configuration](#with-your-own-configuration).
3. Let the players download the mod (FastDL). Any web server works: it has to serve a folder with
   `mods/mp_br/mod.ff`, `mods/mp_br/mp_br.iwd` and `mods/mp_br/mod.json`. Use a copy with only those
   files, because the server also writes its logs in `mods\mp_br`. Write the address in
   `br_dedicated.cfg`, with the quotes:

   ```
   set sv_wwwBaseURL "http://your.address:8000/"
   ```

   For example, in a folder with only those files: `python -m http.server 8000`
4. Add the mod and the configuration to the command line of the server:

   ```
   +set fs_game mods/mp_br +exec br_dedicated.cfg +map_rotate
   ```

Load the mod only with `fs_game`. To play with bots, see [Bots](#bots).

> [!WARNING]
> Use the mod only on a server that plays nothing but Battle Royale. It replaces Free-for-All, and it is not
> meant for the other game modes: Battle Royale does not start in them, but the mod is still loaded and some
> of its changes to the game's HUD can stay. For other modes, use another server without the mod.

#### With your own configuration

Keep yours and copy only the Downloads, Battle Royale and Rotation parts of `br_dedicated.cfg`. Your
name, password, rcon and log settings do not affect the mod. Check these:

- **`sv_wwwBaseURL` and `sv_maprotation`:** delete your old lines. If a setting is there twice, the last
  one wins.
- **The rotation:** the maps need `execgts br.cfg` before them, not `dm.cfg`. Do not mix other game
  modes in it.
- **The log:** with the mod loaded it is in `storage\t6\mods\mp_br\`. If a tool such as IW4MAdmin reads
  it, change the path there.
- **Other server scripts:** the ones that give weapons, perks or killstreaks, or that change the health,
  the damage or the respawn, can break the match. If something fails, try without them first.

### Bots

The mod works with the game's own bots and with
[Bot Warfare](https://github.com/ineedbots/t6_bot_warfare). In both cases they loot, fight and run from the
zone.

- **The game's bots:** type `spawnbot 6` in the console (6 is how many) during the countdown of the start.
  They leave when the match ends, so type it again in the next one. It does not work from a configuration file.
- **Bot Warfare** (tested with 1.2.0 on a dedicated server): install it as its page says. It can add the bots
  by itself in every match, from the server's configuration:

  ```
  set bots_manage_fill 8         // How many bots
  set bots_manage_fill_mode 1    // Count only the bots, not the players
  set br_minplayers 9            // One more than the bots: the match waits for a player
  ```

  Bots count for `br_minplayers`. If it is not higher than the number of bots, they start playing on their
  own while the server is empty.

  Do not use `bots_team spectator` with `bots_team_force 1`: the bots die before landing and the match never
  starts. The other team settings change nothing, because there are no teams. The difficulty of the bots is
  the one of Bot Warfare (`bots_skill`).

## Settings

Server dvars. Set them in the server's configuration, or in the console before starting a private match.

| Dvar | Default | What it does |
|---|---|---|
| `br_minplayers` | `2` | Players needed to start |
| `br_lobbytime` | `30` | Seconds to choose where to land |
| `br_showmarks` | `1` | While choosing where to land, players see the points the others have chosen, without names. `0` hides them |
| `br_lootcount` | `70` | Places with loot |
| `br_storm_firstwait` | `60` | Seconds until the zone starts closing |
| `br_storm_shrinktime` | `45` | Seconds the first closing takes |
| `br_storm_scalar` | `0.85` | Each phase lasts this much of the one before |
| `br_storm_beeps` | `5` | Beeps before the zone closes, one per second |
| `br_specialist` | `25` | Chance (%) that a supply drop brings Specialist, every perk in one item. `0` for never |
| `br_dmgscale` | `1` | Multiplies the damage of guns |
| `br_allowxp` | `0` | `1` gives XP, ranks and unlocks as in a normal match |
| `br_lang` | `en` | Language (`en`, `es`) until the game of a player tells its own. Languages without a translation use English |
| `br_itemicons` | `8` | Item markers each player sees at once, `0` for none |
| `br_itemiconrange` | `400` | Distance at which the markers show (40 units are about 1 m) |
| `br_camo_uncommon`, `br_camo_rare`, `br_camo_epic`, `br_camo_legendary` | `0`, `0`, `0`, `15` | Camo of the weapons of each rarity (`15` is gold) |
| `br_debug` | `0` | `1` turns on the chat commands for testing (listed in `br_debug.gsc`). On a dedicated server **anyone** can use them. It also sets `developer`, `developer_script` and `lui_developer` to `1` in the players' games until they close them |

## Troubleshooting

- **"A mod is required to connect to this server, but the server has not configured FastDL":** the
  server has no `sv_wwwBaseURL`.
- **"mods/mp_br/..." failed to download:** open `<sv_wwwBaseURL>mods/mp_br/mod.json` in a browser from
  outside the server. If it does not open, check the address, the port and the firewall. If it does, the
  file in the message is missing from the web server.
- **The match does not start:** it waits until there are `br_minplayers` players.
- **The normal Free-for-All HUD shows, or players have more than one life:** the mod was not loaded, or
  the game mode is not Free-for-All.
- **Chat, console, scoreboard and ESC do not open on the deploy map:** the game blocks those keys while
  a map to choose a location is open. They work again after the deploy.

## Building from source

You need Black Ops II, Python 3 and [OpenAssetTools](https://github.com/Laupetin/OpenAssetTools)
v0.34.1 extracted in `tools\oat` (so that `tools\oat\bin\Linker.exe` exists). Tell the scripts where the
game is with `-GameDir`, or once with the `BO2_DIR` environment variable. In PowerShell:

| Command | What it does |
|---|---|
| `.\tools\build_mod.ps1` | Builds the mod and installs it in `storage\t6\mods\mp_br` |
| `.\tools\serve.ps1` | Builds it and starts a LAN server that players can download it from |
| `.\tools\compile_test.ps1 -RunSec 300 -ExtraArgs '+set br_testbots 6'` | Plays a match with bots on a local server and prints the script errors |
| `.\tools\package.ps1` | Makes the files of a release in `dist\` |

| Folder | Contents |
|---|---|
| `mod\scripts\mp` | Server scripts (GSC): `_br.gsc` and one module per topic in `br\` |
| `mod\raw`, `mod\zone_source` | HUD (LUI: `brhud.lua` and one module per topic in `br\`), materials and images of `mod.ff` |
| `mod\iwd` | Client script (CSC) |
| `mod\art` | Sources of the images (SVG), `build_images.py`, which converts them to `.iwi`, and `build_models.py`, which makes the armor and medkit models and the material of the zone wall |
| `server` | Example configuration of a dedicated server |
| `tools` | Build and test scripts, and `make_wall.py`, which makes the models of the zone wall on every build |

To add a language, copy `mod\scripts\mp\br\lang\br_text_en.gsc`, translate it and register it in
`br_lang.gsc`, where the steps are. The rules of the match are in `br_rules.gsc` for private matches and
in `server\gamesettings\br.cfg` for dedicated servers. They must be the same, and the build checks it.

## Credits

- **[Slvr11](https://github.com/Slvr11):** the original battleRoyale mod.
- **SoyRA:** this mod for Black Ops II.
- **[Plutonium](https://plutonium.pw/):** the client that makes this possible, and what the mod was
  written with:
  - its [modding guides](https://plutonium.pw/docs/modding/) and the reference of its
    [script functions](https://plutonium.pw/docs/game-features/scripting/),
    [dvars](https://plutonium.pw/docs/game-features/dvar/),
    [commands](https://plutonium.pw/docs/game-features/command/) and
    [LUI](https://plutonium.pw/docs/game-features/lui/);
  - [t6-scripts](https://github.com/plutoniummod/t6-scripts), the scripts of the game, which
    [DeepWiki](https://deepwiki.com/plutoniummod/t6-scripts/1-overview) explains by topic;
  - [client-raw-assets](https://github.com/plutoniummod/client-raw-assets), the HUD and menu files of
    Plutonium.
- **[OpenAssetTools](https://github.com/Laupetin/OpenAssetTools)** by Laupetin and contributors: `mod.ff`
  is built with it.

### Vibecoded

This mod was fully vibecoded with [Claude Desktop](https://claude.com/). Part of the idea was to see how it
does with a whole project on a real PC: Claude wrote the code, started the game server, ran the matches
with bots and read the logs. SoyRA decided what the mod had to be, played the tests and said what to fix.

## License

[MIT](LICENSE). It covers the code, the images and the models (armor, medkit and zone wall) of this repository,
which has no game files: the other models, sounds and weapons are used by name. The built `mod.ff` also
carries four small shader sets of the game, which OpenAssetTools adds because the images and models need them. The screenshots in `docs\img` show content of the
game, which belongs to its owners and is not under this license.

This is a fan project, not affiliated with or endorsed by Activision, Treyarch or Plutonium. Call of Duty
is a trademark of Activision.
