# taomarchy-tabs-in-fullscreen

A browser put in fullscreen with the Omarchy key (SUPER + F) keeps its tabs
and address bar.

- Without it, SUPER + F tells the browser it is fullscreen, and the browser
  hides its tabs and address bar.
- Applies to Chromium, Chrome and Brave windows. Web apps and every other app
  go fullscreen as before.
- Fullscreen the browser starts itself (F11, the fullscreen button of a
  video) is not changed: tabs are hidden there, as they should be. When the
  video leaves fullscreen, the window is back in fullscreen with tabs.
- Taking fullscreen over from another window (ALT + TAB from a fullscreen
  window) also keeps the tabs.
- Leaving: SUPER + F again.
- Needs Omarchy with the Lua Hyprland config. Made and tested on Hyprland
  0.56.2.

## Install

Clone the repository, then add the line below to `~/.config/hypr/bindings.lua`,
after any line that changes the SUPER + F key:

```bash
git clone https://github.com/praxis-dev/taomarchy-tabs-in-fullscreen ~/.local/share/taomarchy-tabs-in-fullscreen
```

```lua
dofile(os.getenv("HOME") .. "/.local/share/taomarchy-tabs-in-fullscreen/tabs-in-fullscreen.lua")
```

Then apply and check:

```bash
hyprctl reload && hyprctl configerrors
```

## Uninstall

Remove the line and run `hyprctl reload`.

## Settings

At the top of `tabs-in-fullscreen.lua`:

- `M.classes`: the windows that keep their tabs, as Lua patterns matched
  against the window class. Find a window's class with `hyprctl clients`.
- `M.keys`: the keys that toggle fullscreen.
- `M.below_bar`: `true` fills the screen below the bar, `false` covers the
  bar. Left at `nil`, it is below the bar when the "bar always visible" tweak
  is loaded from `~/.config/hypr/bindings.lua`, and over the bar otherwise.

## How it works

Hyprland keeps two fullscreen states per window: the one it lays the window
out by, and the one it tells the app. For a browser window, the fullscreen
key sets only the first (the `fullscreen_state` dispatcher), so the window
fills the screen and the browser, not told, keeps its tabs.

## License

MIT
