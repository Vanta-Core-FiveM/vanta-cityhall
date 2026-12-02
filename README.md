# vanta-cityhall

City hall for [Vanta Core](https://github.com/Vanta-Core-FiveM/vanta-core). Forked from qb-cityhall.

- **IDs and licences:** buy a new ID card, driver licence or weapon licence from the clerk. The driver licence
  needs the driving school to pass you first, the weapon licence needs the police to grant it
  (the character's `licences` metadata). Prices are per city hall in `config.lua`.
- **Job centre:** take any civilian job on the list (`Config.SelfServiceJobs`: civilian, taxi, tow, trucker,
  garbage, bus, reporter, hot dog stand). Other jobs are hired by their boss.
- **Driving school:** ask the clerk for lessons and the school's instructors are told (a notification when
  they're online, a text through vanta-phone either way). An instructor standing next to a student passes them
  with `/drivinglicense [id]`.
- **Several city halls and driving schools**, each with its own blip and clerk.

The city hall menu is a Vanta UI page. No qb-menu or PolyZone needed.

## Requirements

- [vanta-core](https://github.com/Vanta-Core-FiveM/vanta-core)
- [vanta-inventory](https://github.com/Vanta-Core-FiveM/vanta-inventory) (or the inventory set in vanta-core's
  `Config.Integrations.Inventory`), for the cards

### Optional

- [vanta-target](https://github.com/Vanta-Core-FiveM/vanta-target): the clerks use target. Without it, or with
  `setr UseTarget false`, they use [E] prompts
- [vanta-phone](https://github.com/Vanta-Core-FiveM/vanta-phone): driving lesson requests arrive as a text

## Installation

Put this folder in your `resources` directory and add, after `vanta-core`:

```cfg
ensure vanta-cityhall
```

It also answers to the `qb-cityhall` name. Settings are in `config.lua`.

Starter IDs for new characters are given by vanta-multicharacter, not here.

### For other resources

Add a job to the job centre list from your **server** code (it must exist in vanta-core's shared jobs):

```lua
exports['vanta-cityhall']:AddCityJob('mechanic', { grade = 0 })
```

## Security

The server decides. It finds the city hall or driving school from where the player's ped actually is
(`Config.MaxDistance`), takes prices and the job list from its own config, checks the `licences` metadata before
selling a licence, and rate limits purchases, job changes and lesson requests (`Config.Cooldowns`). The page only
asks for one item or job by name.

### Changes from qb-cityhall

- **Anyone could get free IDs and licences, any time, anywhere:** `qb-cityhall:server:getIDs` handed out the
  starter items (ID card and driver licence) to any client that sent it. Removed; vanta-multicharacter gives
  starter items once when a character is made.
- **Anyone could buy a weapon licence (or a driver licence) without being granted one:** the purchase event never
  checked the `licences` metadata; only the menu hid the option. The server now checks it.
- **Licences could be bought from anywhere on the map:** the purchase event had no distance check and took the
  city hall number from the client. The server now finds the hall from the player's position.
- **The job centre's distance check used coordinates sent by the client**, so any client could take a job from
  anywhere by sending the city hall's coordinates. The server now uses the ped's position.
- **Anyone could spam mail to any character:** the driving school event took the list of "instructors" from the
  client. The list now comes from config, and requests are rate limited.
- The driving school mail went through a client event that sent mail via `qb-phone:server:sendNewMail`, with the
  student's details pasted into HTML. Now the server sends a plain text through vanta-phone.
- A full inventory kept the money and gave nothing; now the money is refunded. A bad city hall number from the
  client crashed the handler.
- The "you have received your licence" message was shown by the client before the server had even charged you.
- `/drivinglicense` now needs the student next to the instructor and tells non-instructors they can't use it.
- Replaced: qb-menu and PolyZone, with the Vanta UI page and built-in box zones. qb-target with vanta-target.

## Testing

```sh
lua tools/test_server.lua
```

Runs the server code against fake natives (63 checks: the old free-item, licence, distance, job and mail holes,
buying and refunds, rate limits, the job centre and AddCityJob, driving lessons, `/drivinglicense`, and every
text key).

## Credits

Based on qb-cityhall by Kakarot and the QBCore Framework team; their history is kept in this repository's git log.

## License

GPL-3.0, like qb-cityhall (see LICENSE).
