# KDE Layout Switch

Switch between native **KDE Plasma** panel/dock layouts with one command or a native Plasma window: the 4 layouts side by side, drawn over your own wallpaper with the icons they really add, plus **Restore**, **Apply** and **Exit** (keyboard: arrows, Enter, Esc; English or Portuguese). The window is a small QML Plasma widget shown by `plasmawindowed` (part of Plasma); the logic is one POSIX shell script. Nothing extra to install. It drives Plasma's own scripting API through `dbus-send`.

> **Tested on:** Fedora 45, KDE Plasma 6. It should work on other distros with Plasma 6, but that is untested. You are free to download and try it; if something breaks, please open an issue.
>
> **Testado em:** Fedora 45, KDE Plasma 6. Deve funcionar em outras distros com Plasma 6, mas isso não foi testado. Fique à vontade para baixar e testar; se algo quebrar, abra uma issue.

## Layouts

| Name | In the window | What you get |
|---|---|---|
| `modern-dock` | Modern | Inspired by GNOME 51: top bar with the app launcher on the left, the clock with date and the notifications bell centered on the screen, tray and a logout-screen button (log out, restart, shut down) on the right; no app menu. Floating bottom dock like GNOME's dash: pinned apps and open windows, and trash (apps open from the launcher in the top bar); always visible, moves away from windows only on short screens |
| `classic` | Classic | One bottom panel: app launcher, pinned apps and open windows, tray, time over date, show desktop. KDE's own default thickness; on ultrawide screens kept at 21:9, centered |
| `left-dock` | Side dock | Inspired by Ubuntu 26.04: full-width top bar with the Global Menu on the left, the clock and the bell centered on the screen, tray and logout button on the right; right below it a left dock with the **fullscreen** launcher (Application Dashboard) first, then pinned apps and open windows, trash at the bottom; both opaque in the same color, always visible. The Dashboard follows your theme (it is forced dark by default) |
| `top-compact` | Compact | One slim top panel: app launcher, open windows, tray, clock with date, logout-screen button. On ultrawide screens kept at 21:9, centered |

Panel sizes follow the screen and snap to full icon sizes (Plasma rounds icons down to 16/22/32/48/64): top bars 26px (still 22px icons: Plasma shrinks widget margins on thin panels; Compact 30px, 40px from 1440p), docks 40px on short screens and 56px otherwise (32/48px icons), classic 40/46px (KDE's default, below the 52px where the tray would switch to two rows).

Launchers show your distribution's logo (`start-here`, what Fedora's own KDE settings use): Breeze's KDE symbol fills only ~12% of its square and looks tiny in a 30px bar; without a distribution logo the launcher shows the KDE symbol. Widgets get a little air between them (Plasma puts 4px; a tiny 2px spacer makes it 10px). Only panels and their widgets change: never your theme, icons, colors, wallpaper or desktop widgets (`test.sh` checks the scripts for it). The top bar's Global Menu shows menus only for apps that export them (KDE/Qt apps); for others that part of the bar stays empty.

Input-method users (Chinese, Japanese, Korean, Hindi, … — the same list as KDE's default panel) also get the input method widget.

Pinned apps: browser, file manager, Konsole, System Settings (your defaults via `preferred://`). Widgets missing on your Plasma are skipped, never an error; if the Application Dashboard (package `kdeplasma-addons`) is missing, Side dock uses the normal launcher.

## Install

```sh
./install.sh            # script to ~/.local/bin, window widget, menu entry "Panel Layout"
./install.sh --uninstall   # keeps backups
./install.sh --purge       # also deletes the backups
```

Requires `dbus-send` and a running Plasma 6 session (5.27 lacks floating, fit-width and dodge-windows panels).

## Usage

```sh
kde-layout-switch                 # open the window (stays open; Apply, Restore, Exit)
kde-layout-switch --list
kde-layout-switch modern-dock     # apply
kde-layout-switch --dry-run left-dock   # print the Plasma script, change nothing
kde-layout-switch --restore       # undo the last change
kde-layout-switch --restore original   # back to your own panels
kde-layout-switch --save-original # keep your current panels for Restore (once; the window does it on open)
```

Before any change the current panels are saved with Plasma's own snapshot (`dumpCurrentLayoutJS`) to `~/.local/share/kde-layout-switch/` (last 5 kept). Your own panels are saved once, the first time you open the window or apply, as `original.js`; the window's **Restore** button brings them back. Restoring rebuilds the panels live: Plasma is **not** restarted, so no open app is closed, and wallpaper and desktop widgets are not touched. `--restore` saves the current state first, so running it again undoes it. Applying **removes all existing panels, on every screen**; the new ones are built on the main screen only.

## License

GPL-2.0, see [LICENSE](LICENSE).
