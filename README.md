# Bellas Österreich-Reise

An offline learning game about the nine Austrian Bundesländer for Volksschule children (ages 6–10), made for the Samsung Galaxy Tab A11+. Bella, a black-and-white kitten, collects passport stamps on a journey across Austria.

**Status:** prototype with four playable Bundesländer: Wien (photo safari), Steiermark (set the stopped clock in Graz), Salzburg (concert: find the notes, play the melody on bells) and Kärnten (14 castle gates: pairs, shadows and rows). No internet permission, no ads, no accounts, no data collection.

## Structure
| Folder | Content |
|---|---|
| `content/` | Facts (each with a source), questions, spoken lines, map outline |
| `core/` | Content, save file, difficulty rules, speech, shared controls |
| `scenes/` | Story, map, passport, settings, break screen |
| `minigames/` | `minigame_base.gd` holds the shared flow; each minigame adds its mechanic |
| `tools/` | Image generation, sprite cutting, map, sounds, content check, APK export |
| `art_raw/` | Every generated image and the cost log `ledger.jsonl` |

## Commands
```sh
GODOT=/path/to/godot tests/run.sh          # content check, unit checks, robot playthrough at 3 levels
python3 tools/gen_images.py --status       # estimated spend so far
python3 tools/build_sprites.py             # raw images -> game images
GODOT=... ANDROID_HOME=... JAVA_HOME=... BELLA_KEYS=... tools/export_apk.sh
```
Needs Godot 4.7.2 with Android export templates, Android SDK 36, JDK 21, Python with Pillow and NumPy, ffmpeg.

`BELLA_KEYS` is a folder with `bella-release.keystore` and `password.txt`. They are never committed. Updates only install over an existing version if they are signed with the same key.

## Automatic checks and builds
- **Check** runs for every pull request and every change on `main`: content, rules, and a robot playthrough of all levels. Its screenshots are attached to the run.
- **Build APK** makes the signed APK. Start it under Actions > Build APK > Run workflow, or push a tag such as `v0.2.0`. The APK is attached to the run for 14 days.
- **Web preview** publishes the game as a public website on GitHub Pages, at https://kuenstl.github.io/bella-auf-reisen/. It only runs when started by hand under Actions > Web preview > Run workflow. Once before the first run: Settings > Pages > Source > GitHub Actions. To take the site down: Settings > Pages > Unpublish site.

The build needs two repository secrets: `BELLA_KEYSTORE_BASE64` (the keystore as Base64 text) and `BELLA_KEYSTORE_PASSWORD`. While the repository is public, any signed-in GitHub user can download the attached files.

For a new version, raise `version/code` and `version/name` in `export_presets.cfg` and `config/version` in `project.godot`.

## Replacing pictures and voices
- All pictures for Wien, Steiermark, Salzburg and Kärnten are final. Full-screen pictures need `compress/mode=1` and `compress/lossy_quality=0.92` in their `.import` file; the content check tells you. An image is used as soon as `assets/images/<id>.webp` exists. Until then `core/art_view.gd` draws a placeholder.
- A recorded line is used as soon as `assets/audio/voice/<id>.ogg` exists. Until then the tablet's own German voice reads the text.
- The Austrian computer voice Ingrid (Azure Speech) reads all lines. After changing a text, run this again; it only makes new or changed lines and never overwrites your own recordings. The content check fails if a recording says an old text; `--clean` deletes such files. `--list` shows all ids and texts without sending anything.

```sh
az login
AZURE_SPEECH_ID=<resource id> AZURE_SPEECH_REGION=swedencentral python3 tools/make_voices.py
```

## Adding a Bundesland
Add `content/<id>.json` and the id under `playable` in `content/common.json`, with a `next_<id>` line. The order under `playable` is the round trip that Bella suggests. `game` chooses the minigame (`safari`, `concert`, `gates` or `clock`). Ids of facts, tasks and stickers must be unique across all Bundesländer; the content check tells you.

A melody has all notes with their length for the final concert, and three parts of at least five notes to play back. Only use music whose composer died more than 70 years ago.

For `clock`, every thing has four times: `full`, `half`, `quarter` and a small sum (`riddle`). Use real times where they exist. `travel` and `from` hold the grammar for names with an article ("in die Steiermark").

## Difficulty rules
- Two errors in a row on a task: a hint appears.
- Three tasks in a row solved at the first try: one level up in the next round.
- Two hints in one round: one level down in the next round.
- Each visit asks new things first, then the ones not asked for longest. The order is kept in the save file.
- At most one missed place and one missed question come back per visit, so a round never repeats as a whole.
- Small and odd things (Resi, a pyramid) are only in the picture while Bella asks for them, and never appear in the place the child is looking at.

## Before publishing
The pictures were made with the Gemini API. Its terms bar use in apps aimed at under-18s, and it is unresolved whether that covers pictures made beforehand. Get a written answer from Google or replace the pictures before any public release.

## Credits
- Borders: Flooh Perlot, based on Statistik Austria (data.statistik.gv.at), CC BY 4.0, simplified: https://github.com/ginseng666/GeoJSON-TopoJSON-Austria
- Railway lines: Natural Earth, 10m railroads (public domain), plus the Koralmbahn by hand. `tools/build_rails.py` finds the routes between the capitals.
- Font: Andika, SIL Open Font License 1.1 (`assets/fonts/OFL.txt`)
- Engine: Godot, MIT license
