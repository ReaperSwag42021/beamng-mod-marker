# BeamNG Modmarkeerder

<img src="Modmarkeerder.png" width="72" alt="BeamNG Modmarkeerder icon">

**Flag vehicle mods while you drive. Review the list when you quit.**

A Windows utility for sorting through your BeamNG.drive mod library. Flag a vehicleâ€™s mod package in-game and get a plain-text checklist on your desktop at the end of the session.

## Quick start

1. Select **Code â†’ Download ZIP** and extract the archive.
2. Close BeamNG.drive for first-time setup, then double-click **BeamNG Modmarkeerder.exe**. The dashboard opens without a command prompt. Click **Start BeamNG** to launch the game through Steam.
3. Get into a modded vehicle and press **Ctrl+Alt+F10** to flag its package. Press it again in a vehicle from the same package to undo the flag.
4. Press **Ctrl+Alt+F11** to toggle **Needs work/update** for the current modded configuration. The dashboard labels both kinds of marks and the desktop report lists them under separate headings. To undo a flag, select its row and click **Verwijder markering**.
5. Keep the helper window open until the game exits. If any flags remain, look for a timestamped **BeamNG - gemarkeerde automods** text file on your desktop.

## What the report contains

Each entry shows the vehicle model, its mod packageâ€™s full path, and the configuration when available. A ZIP can contain multiple vehicles and configurations. Review the list before removing a package. The helper leaves your mod files in place.

## Troubleshooting

| Problem | What to check |
| --- | --- |
| Shortcut does nothing | Enable the add-on in the Mod Manager. To rebind it, search for **Modmarkeerder** under **Options â†’ Controls**. |
| No report appeared | Keep the helper open until BeamNG exits and make sure at least one package is flagged. |
| Custom BeamNG user folder | Pass **-UserFolder** followed by the path to the active user folder when starting the helper from a command prompt. |
| Package not detected | Standalone ZIPs and identifiable packages under **mods/unpacked** are supported. Some loose parts cannot be mapped to a package. |

## Source and uninstall

The Windows dashboard uses **Modmarkeerder.ps1** and **Modmarkeerder.xaml**. The launcher source is in **Launcher.cs**. The Lua and input-binding files are in the [beamng directory](beamng). Repack the contents of that directory as **modmarkeerder_beamng.zip** after editing the add-on.

To uninstall, close BeamNG.drive and remove **modmarkeerder_beamng.zip** from your BeamNG user folderâ€™s **mods** directory.
