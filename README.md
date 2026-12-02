# BeamNG Modmarkeerder

**Flag vehicle mods while you drive. Review the list when you quit.**

A Windows utility for sorting through your BeamNG.drive mod library. Flag a vehicle’s mod package in-game and get a plain-text checklist on your desktop at the end of the session.

## Quick start

1. Select **Code → Download ZIP** and extract the archive.
2. Close BeamNG.drive for first-time setup, then double-click **Start Modmarkeerder.cmd**. The helper installs the add-on and starts the game through Steam.
3. Get into a modded vehicle and press **Ctrl+Alt+F10** to flag its package. Press it again in a vehicle from the same package to undo the flag.
4. Keep the helper window open until the game exits. If any flags remain, look for a timestamped **BeamNG - gemarkeerde automods** text file on your desktop.

## What the report contains

Each entry shows the vehicle model, its mod package’s full path, and the configuration when available. A ZIP can contain multiple vehicles and configurations. Review the list before removing a package. The helper leaves your mod files in place.

## Troubleshooting

| Problem | What to check |
| --- | --- |
| Shortcut does nothing | Enable the add-on in the Mod Manager. To rebind it, search for **Modmarkeerder** under **Options → Controls**. |
| No report appeared | Keep the helper open until BeamNG exits and make sure at least one package is flagged. |
| Custom BeamNG user folder | Pass **-UserFolder** followed by the path to the active user folder when starting the helper from a command prompt. |
| Package not detected | Standalone ZIPs and identifiable packages under **mods/unpacked** are supported. Some loose parts cannot be mapped to a package. |

## Source and uninstall

The Windows helper is in **Modmarkeerder.ps1**. The Lua and input-binding files are in the **beamng** directory inside [the source bundle](BeamNG-Modmarkeerder-repobestanden.zip). Repack the contents of that directory as **modmarkeerder_beamng.zip** after editing the add-on.

To uninstall, close BeamNG.drive and remove **modmarkeerder_beamng.zip** from your BeamNG user folder’s **mods** directory.
