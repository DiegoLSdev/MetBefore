# Changelog

## 1.3.0
- Two new statuses: **Revenge** (WoW's Revenge icon) and **Abusive** (a rat icon that ships with the addon in `Media/`).
- Alerts list the most important first: Abusive → Avoid → Revenge → Cool → Neutral. Abusive plays the raid warning, Revenge a battle horn when the client has it.
- One alert checkbox per status in the options, and filter buttons for every status in the list.
- Right-click menu offers every status directly.
- `/mb revenge Name note` and `/mb rat Name note`.
- New previews with invented players and notes.
- Repo banner (`docs/banner.png`, source in `docs/banner.html`).

## 1.2.0
- Battlegrounds: the alert is split into **Your team** and **Enemy team**, with the Alliance / Horde crest, using the battleground scoreboard. Players who join later are alerted as they appear.
- Each saved player now stores their faction (Alliance / Horde), picked up automatically from groups, the scoreboard and the tooltip, or set by hand in the editor.
- Faction crest next to each name in the list, the recent tab and the alert.
- Faction filter in the list: Both factions → Alliance → Horde.
- New **Preview BG** button in the options, and `/mb test bg`.
- `/mb check` inside a battleground re-checks both teams.

## 1.1.0
- New options to turn group alerts on or off for Cool and Avoid players (Neutral was already optional).
- New **Preview alert** button in the options; it shows the alert as it will look with your current options.
- `/mb test` (or `/mb preview`) now follows your alert options too.

## 1.0.0
- Player list with a status (cool / avoid / neutral) and a note, shared across all your characters.
- On-screen, chat and sound alert when someone from your list joins your group.
- Your note in the player tooltip.
- Entry in the player right-click menu.
- Level reminders (filled in automatically when the note says "level 25").
- Recent tab with the people you have grouped with.
- Alert when someone from your list whispers you.
- /mb slash commands.
