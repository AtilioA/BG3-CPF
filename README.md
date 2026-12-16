# Baldur's Gate 3 Character Preset Framework
[![On Nexus Mods](https://img.shields.io/badge/Get_it_on-Nexus_Mods-orange?logo=nexus-mods&logoColor=white)](https://www.nexusmods.com/baldursgate3/mods/19805)
[![CPF mod generator](https://img.shields.io/badge/CPF-mod_generator-blue?logo=websitehttps://www.nexusmods.com/baldursgate3/mods/19805tack&logoColor=white)](https://bg3-cpf.vercel.app/)
[![Support me on Patreon](https://img.shields.io/endpoint.svg?url=https%3A%2F%2Fshieldsio-patreon.vercel.app%2Fapi%3Fusername%3Dvolitio%26type%3Dpatrons&style=flat)](https://patreon.com/volitio)

**Character Preset Framework (CPF)** is a framework for *Baldur's Gate 3* that enables players to save, share, and apply complete character appearance presets. Users can access CPF via the in-game interface (default keybind: `SHIFT+P` configurable through MCM) to capture their character's appearance and apply presets from other players or mods.

Mod authors can create and distribute character preset mods, providing players with ready-to-use character appearances. The framework handles all the complexity of character appearance data, including automatic dependency detection for modded assets, compatibility validation, and seamless integration with the game's character creation system.

## Features

- **Complete appearance capture**: Save all aspects of character appearance including visuals, colors, body type, race, and modded assets.
- **Preset sharing**: Export presets as JSON files to share with other players or import community-created presets.
- **Automatic dependency detection**: Automatically identifies and tracks all mods used in a preset, warning users about missing dependencies.
- **Compatibility validation**: Validates preset compatibility with the target character (race, body type, body shape) before application.
- **Real-time preview**: View preset details, author information, version, and required mods before applying.
- **MCM integration**: Seamless integration with Mod Configuration Menu for easy access and keybinding management.
- **Mirror (appearance change) full support**: Save and apply presets during magic mirror usage.
- **Character creation partial support**: Save presets during character creation.
- **Edit user presets**: As the host, expand **Edit preset** on an unarchived user preset to change its name, author or version. You can also capture your current character’s appearance, race and body again. Confirming updates the existing file without changing its ID or filename.
- **Preset management**: Archive/unarchive presets, delete archived user presets, reset preset index, and organize your preset library.
- **Localization support**: Displays strings in the user's preferred language if translations are provided.

## Contributing & support

CPF is open-source and contributions are welcome! You can support the project by submitting **issues**, **PRs** or via Patreon/Ko-fi:

[![Support me on Ko-fi](https://raw.githubusercontent.com/doodlum/nexusmods-widgets/main/Ko-fi_40px_60fps.png)](https://ko-fi.com/volitio)

[![Support me on Patreon](https://img.shields.io/endpoint.svg?url=https%3A%2F%2Fshieldsio-patreon.vercel.app%2Fapi%3Fusername%3Dvolitio%26type%3Dpatrons&style=for-the-badge)](https://patreon.com/volitio)

## Requirements
- **Script Extender** v29+
- **Mod Configuration Menu** (MCM) - for keybinding and settings management
