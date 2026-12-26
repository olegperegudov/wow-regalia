<p align="center">
  <img src="docs/logo.png" width="160" alt="Regalia logo" />
</p>

<h1 align="center">Regalia</h1>

<p align="center">Switch your spec and the right gear goes on by itself.</p>

<p align="center">
  <b>Never tank in your healing gear again</b><br/>
  <b>Both specs and their gear sets in one small bar</b>
</p>

## Get it

<p align="center">
  <a href="https://github.com/olegperegudov/wow-regalia/releases/latest/download/Regalia.zip"><img src="https://img.shields.io/badge/Download-Regalia.zip-c8901a?style=for-the-badge" alt="Download Regalia.zip" /></a>
</p>

1. **Unzip** it into `World of Warcraft/_forever_/Interface/AddOns/`. You should end up with `AddOns/Regalia/Regalia.toc`.
2. **Restart the game**, or type `/reload` if you are updating.
3. Save your gear sets in the game's own Equipment Manager, then type `/regalia` and drag each set into its spec.

Or hand it to your AI agent: *"Install the WoW addon github.com/olegperegudov/wow-regalia"*. Updating is the same request again. Every version is on the [releases page](https://github.com/olegperegudov/wow-regalia/releases).

## One bar: your specs and what you are wearing

Click a spec to switch to it. Its first gear set goes on, also when you switch from the talent window. Click the set to pick another one for the same spec.

![The bar](docs/screenshots/bar.jpg)

The mark tells you if the set is really on:

- **Green check**: you wear all of it.
- **Yellow !**: something is off, but it is in your bags.
- **Red cross**: a piece is not with you. It is in the bank, sold or mailed.

## You decide which set belongs where

Drag sets into a spec. The top one goes on when you switch, the others wait in the list. One set can sit in both specs. Names, size and the length of the list are here too.

![Settings](docs/screenshots/settings.jpg)

## Put it anywhere

The bar starts under the minimap. Press **Move the bar** in the settings, drag it, press **Lock the bar**. **Under the map** takes it back.

## Good to know

- The game does not let you change spec or swap a whole set in combat, so the bar turns pale until the fight is over.
- It uses the Equipment Manager sets you already have and does not make new ones.
- Settings are saved for each character. `/regalia` or a right-click on the bar opens them.
- The bar belongs to the minimap: hide the map and the bar hides with it, wherever it stands.

## Something wrong, or missing?

[Open an issue](https://github.com/olegperegudov/wow-regalia/issues/new/choose). I play a paladin, so other classes have been tried less. A screenshot and one line on what you expected are plenty. Issues are read, and they decide what comes next.

## More

What changed: [CHANGELOG.md](CHANGELOG.md). Made for WoW Forever, free, MIT license.

<sub>World of Warcraft is a trademark of Blizzard Entertainment. This is a fan-made addon, not affiliated with Blizzard.</sub>
