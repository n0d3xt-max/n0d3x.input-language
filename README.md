# n0d3x.input-language

Omarchy bar widget showing the active keyboard input language (xkb layout), with
a flyout panel to pick the active layout and manage which layouts are enabled.

## Features

- Shows the current layout (e.g. `EN`, `RU`) in the bar.
- Left-click opens a flyout listing the active languages; click one to activate it.
- Right-click or scroll wheel cycles to the next layout; middle-click cycles back.
- The flyout's gear button switches to a manage view where you can toggle which
  layouts are active (persisted to `~/.local/state/omarchy/plugins/n0d3x.input-language/config.json`).
- The manage view also has a search field to find and add any other layout
  installed on the system (type to filter, click to add, Enter adds the first match).
- Keyboard shortcut: the default install binds `SUPER + SHIFT + SPACE` to cycle
  layouts via `hyprctl switchxkblayout all next`.

## Requirements

- Omarchy (Hyprland + Quickshell shell)
- `hyprctl` (from `hyprland`)

## Installation

```
omarchy plugin add https://github.com/n0d3xt-max/n0d3x.input-language.git --enable
```

It will be placed in the right bar section by default. Move it with:

```
omarchy bar move n0d3x.input-language --section right
```

## Removal

```
omarchy plugin remove n0d3x.input-language
```

This removes the plugin code but leaves persisted state in
`~/.local/state/omarchy/plugins/n0d3x.input-language/`. Delete that directory to
fully reset. The `SUPER + SHIFT + SPACE` keybinding is not managed by the plugin;
remove or rebind it in `~/.config/hypr/bindings.lua`.

## Configuration

Enabled layouts are stored in
`~/.local/state/omarchy/plugins/n0d3x.input-language/config.json`:

```json
{ "version": 1, "enabled": ["us", "ru"] }
```

Manage them from the flyout's gear view — no manual editing required.

## Links

![preview](preview.png)
- MIT License, see [LICENSE](LICENSE).

## License

MIT