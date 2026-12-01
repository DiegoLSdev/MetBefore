# MetBefore

![MetBefore: remember who you played with, and know the moment they join your group](docs/banner@2x.png)

**We've met before.** A WoW Forever addon that lets you keep a note on the people you play with, and warns you when you run into them again.

| Status | Icon | Example note |
|---|---|---|
| **Cool** | green check | "This healer heals like a demon" · "Saved my life against 3 enemies in PvP" |
| **Avoid** | red cross | "Disrespectful to the rest of the group" · "Rolls Need on gear he can't use" · "Leaves you alone in BGs" |
| **Revenge** | Revenge (crossed swords) | "Ganked me 4 times in Stranglethorn. Payback time." |
| **Abusive** | rat | "Camps lowbies at the flight master and insults them" |
| **Neutral** | question mark | just a note |

No need to add anyone as a friend, and no more friend lists full of people you can't remember.

## Features

- **Group alert.** When someone from your list joins your group (or you join theirs), an on-screen alert shows their note and plays a sound: a raid warning for Abusive and Avoid, a softer sound for Cool, and a battle horn for Revenge (when the client has it). The most important ones are listed first: Abusive → Avoid → Revenge → Cool → Neutral. It is also printed in chat.
- **Battlegrounds: your team vs. enemy team.** Inside a battleground, MetBefore reads the scoreboard and splits the alert into **Your team** and **Enemy team**, each with its Alliance / Horde crest. Players who join later are alerted as they show up.
- **Alliance and Horde.** Every saved player keeps their faction (picked up automatically, or set in the editor). The list shows the crest next to each name and can be filtered by faction.
- **Tooltip note.** Hover a saved player to see your note.
- **Right-click → MetBefore.** On unit frames, chat names or the group: *Add note*, or straight to *Cool*, *Avoid*, *Revenge* or *Abusive*.
- **Level reminders.** If the note says "level 25" (or "lvl 25", "lv 25"), the reminder is filled in automatically, and when you reach that level you get a reminder of who you planned to group with. It only fires on the character that set it.
- **Recent.** Keeps the last 60 people you grouped with, so you can save someone even after they've left.
- **Whisper alert.** If someone from your list whispers you, you get a reminder (once per session).
- **Encounter count.** "You've met 3 times · Last time: 22/11/2026 (Blackrock Depths)".
- **Alert options.** At the bottom of the `/mb` window you choose which statuses alert you (Cool, Avoid, Revenge, Abusive, Neutral), plus sound, tooltip note and whisper alerts. The **Preview alert** and **Preview BG** buttons show exactly what the alert will look like with those options.
- Your list is **shared across all your characters** and **private**: nobody in the group knows you saved them.

## Commands

| Command | What it does |
|---|---|
| `/mb` | Toggle your list |
| `/mb add [Name] [note]` | Open the editor (no name: uses your target) |
| `/mb + Name note` | Save as cool right away |
| `/mb - Name note` | Save as avoid right away |
| `/mb revenge Name note` | Save as revenge right away |
| `/mb rat Name note` | Save as abusive right away |
| `/mb del Name` | Delete |
| `/mb check` | Check your current group (or both teams in a battleground) |
| `/mb test` | Preview the group alert with your current options |
| `/mb test bg` | Preview the battleground alert (your team / enemy team) |
| `/mb reset pos` | Move the alert back to its default place |
| `/mb Name` | Print what you have on that player |

Move the alert with **Shift + drag**. Click closes it; right-click closes it and opens your list.

In the editor, **Enter** saves and **Shift + Enter** adds a new line.

## Installation

1. Close WoW Forever.
2. Copy the `MetBefore` folder into `_forever_\Interface\AddOns\`. It should look like:
   `_forever_\Interface\AddOns\MetBefore\MetBefore.toc`
3. Start the game and check that MetBefore is enabled in the AddOns list.
4. Type `/mb test` to see what the alert looks like.

If the game marks it as out of date, enable "Load out of date AddOns".

## Limitations

- An addon only sees **name and realm**. If someone plays an alt or renames their character, there is no way to know.
- Without being friends, the game doesn't tell an addon whether someone is online: the alert fires when you cross paths (group, whisper or mouseover).

## Development

Tests run outside the game with Lua 5.1 and simple API stubs:

```
lua5.1 tests/run.lua .
```

## Feedback and contributing

MetBefore is still young, and feedback from players helps a lot:

- 🐞 **Found a bug?** Open a [bug report](../../issues/new?template=bug_report.yml) and include the output of `/mb check` and a screenshot of the alert.
- 💡 **Have an idea?** Open a [feature request](../../issues/new?template=feature_request.yml).
- 🌍 **Play in another language?** Help [translate it](../../issues/new?template=translation.yml), no coding needed.
- 🔔 **Want to test new versions?** Click **Watch → Custom → Releases**.

Want to write code? Read [CONTRIBUTING.md](CONTRIBUTING.md). Issues in English or Spanish are welcome.

## Banner

`docs/banner.html` is the source of the banner. Render it at 1280×600 (1× and 2×) with any headless browser to update `docs/banner.png` and `docs/banner@2x.png`. All player names in it are invented.

## License

MIT. See [LICENSE](LICENSE).
