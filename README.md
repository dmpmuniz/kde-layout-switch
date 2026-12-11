# KDE Layout Switch

Switch between native **KDE Plasma** panel/dock layouts with one command or a native Plasma window: the 4 layouts side by side, drawn over your own wallpaper with the icons they really add, plus **Import**, **Export**, **Restore**, **Apply** and **Exit** (keyboard: arrows, Enter, Esc; English or Portuguese). Export your panels to a file, share it, and import layouts made by others. The window is a small QML Plasma widget shown by `plasmawindowed` (part of Plasma); the logic is one POSIX shell script. Nothing extra to install. It drives Plasma's own scripting API through `dbus-send`.

> **Tested on:** Fedora 45 and Debian 13 (Plasma 6.3), KDE Plasma 6. It should work on other distros with Plasma 6, but that is untested. You are free to download and try it; if something breaks, please open an issue.
>
> **Testado em:** Fedora 45 e Debian 13 (Plasma 6.3), KDE Plasma 6. Deve funcionar em outras distros com Plasma 6, mas isso não foi testado. Fique à vontade para baixar e testar; se algo quebrar, abra uma issue.

## Install and run

You need KDE Plasma 6 (Plasma 5.27 does not work). No root, nothing else to install.

1. Download and install:

   ```sh
   git clone https://github.com/dmpmuniz/kde-layout-switch.git
   cd kde-layout-switch
   ./install.sh
   ```

   Or download the source zip from the [latest release](https://github.com/dmpmuniz/kde-layout-switch/releases/latest), unpack it, and run `./install.sh` in that folder.

2. Open **Panel Layout** from your app menu. Pick a layout and click **Apply**. **Restore** brings back your own panels at any time.

Update: `git pull`, then `./install.sh` again. Remove: `./install.sh --uninstall` (keeps your backups) or `./install.sh --purge` (deletes them too).

## Layouts

| Name | In the window | What you get |
|---|---|---|
| `modern-dock` | Modern | Inspired by GNOME 51: top bar with the app launcher on the left, the clock with date and the notifications bell centered on the screen, tray and a logout-screen button (log out, restart, shut down) on the right; no app menu. Floating bottom dock like GNOME's dash: pinned apps and open windows, and trash (apps open from the launcher in the top bar); always visible, moves away from windows only on short screens |
| `classic` | Classic | One bottom panel: app launcher, pinned apps and open windows, tray, time over date, show desktop. KDE's own default thickness; on ultrawide screens kept at 21:9, centered |
| `left-dock` | Side dock | Inspired by Ubuntu 26.04: full-width top bar with the Global Menu on the left, the clock and the bell centered on the screen, tray and logout button on the right; right below it a left dock with the **fullscreen** launcher (Application Dashboard) first, then pinned apps and open windows, trash at the bottom; both opaque in the same color, always visible. The Dashboard follows your theme (it is forced dark by default) |
| `top-compact` | Compact | One slim top panel: app launcher, open windows, tray, clock with date, logout-screen button. On ultrawide screens kept at 21:9, centered |

Panel sizes follow the screen and snap to full icon sizes (Plasma rounds icons down to 16/22/32/48/64): top bars 26px (still 22px icons: Plasma shrinks widget margins on thin panels; Compact 30px, 40px from 1440p), docks 40px on short screens and 56px otherwise (32/48px icons), classic 40/46px (KDE's default, below the 52px where the tray would switch to two rows).

Launchers show your distribution's logo, the one your system really has: `start-here` (Fedora), else the `LOGO` of `/etc/os-release`, else the best icon named after your distribution in your icon folders (Debian: `emblem-debian`; a logo before an emblem, never a white or symbolic variant if there is another). Breeze's KDE symbol fills only ~12% of its square and looks tiny in a 30px bar; with no distribution logo installed the launcher keeps the KDE symbol. An imported layout's launcher logo becomes yours too. Widgets get a little air between them (Plasma puts 4px; a tiny 2px spacer makes it 10px). Only panels and their widgets change: never your theme, icons, colors, wallpaper or your desktop widgets (an imported layout may add its own, see below). The top bar's Global Menu shows menus only for apps that export them (KDE/Qt apps); for others that part of the bar stays empty.

Input-method users (Chinese, Japanese, Korean, Hindi, … — the same list as KDE's default panel) also get the input method widget.

Pinned apps: browser, file manager, Konsole, System Settings (your defaults via `preferred://`). Widgets missing on your Plasma are skipped, never an error; if the Application Dashboard (package `kdeplasma-addons`) is missing, Side dock uses the normal launcher.

## Share layouts

In the window:

- **Export** saves your current panels to one `.json` file (your system's own save dialog). Share it any way you like.
- **Import** adds a file someone shared as a new card, next to the built-in ones. Select it and **Apply**; **Restore** brings your own panels back, as always.
- Click a card's **⋮** button (or right-click the card, or press the Menu key) to add it to your favorites (they come first), move it, or delete it (imported ones only). The grid gets more columns as layouts are added, then scrolls.

What goes in the file: the panels of every screen (edge, thickness, floating, floating widgets, width, also a width you set yourself, kept as a share of the screen, auto-hide, opacity), their widgets **in their order** (spacers too, so a centered clock stays centered), which tray icons are shown or hidden, the widgets on your desktop (their size, and their place: one on the right edge stays on the right edge on any screen) and the settings of the built-in widgets that say nothing about you.

Screens: each screen of the file goes to the same screen here. With fewer screens here, only the first ones are used (one screen: the main one); with more, the file's last screen is used again on the others (a two-screen file on three screens: 1, 2, 2). The card's preview shows the main screen. Never in the file: time zones, places, file paths, sensors, notes, your user name, apps that exist only in your home folder, wallpaper, theme or fonts. The file is plain data: it is never run. When applying, widgets and apps not installed on your system are left out, and the window tells you which.

Desktop widgets from a file are **added** next to yours; yours are never removed. The next change (another layout, or **Restore**) takes the added ones away again.

## Command line

`./install.sh` puts the script in `~/.local/bin`, the window widget in `~/.local/share/plasma/plasmoids` and the menu entry "Panel Layout". It needs `dbus-send` (part of every KDE install) and a running Plasma 6 session.

```sh
kde-layout-switch                 # open the window (stays open; Apply, Restore, Exit)
kde-layout-switch --list
kde-layout-switch modern-dock     # apply
kde-layout-switch --dry-run left-dock   # print the Plasma script, change nothing
kde-layout-switch --restore       # undo the last change
kde-layout-switch --restore original   # back to your own panels
kde-layout-switch --save-original # keep your current panels for Restore (once; the window does it on open)
```

Before any change the current panels are saved with Plasma's own snapshot (`dumpCurrentLayoutJS`) to `~/.local/share/kde-layout-switch/` (last 5 kept). Your own panels are saved once, the first time you open the window or apply, as `original.js`; the window's **Restore** button brings them back. Restoring rebuilds the panels live: Plasma is **not** restarted, so no open app is closed, and your wallpaper and your own desktop widgets are not touched (desktop widgets an imported layout added are removed). `--restore` saves the current state first, so running it again undoes it (the panels only: desktop widgets an imported layout added do not come back). Applying **removes all existing panels, on every screen**; the built-in layouts are built on the main screen only, imported ones on each screen as in the file (see "Share layouts").

## License

GPL-2.0, see [LICENSE](LICENSE).
