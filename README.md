# BeamNG Mod Marker

<img src="Modmarkeerder.png" width="72" alt="BeamNG Mod Marker icon">

**Flag vehicle mods while you drive and review them in the Windows dashboard.**

## Quick start

1. Download a ZIP from [Releases](../../releases) and extract it.
2. Close BeamNG.drive for first-time setup, then double-click **BeamNG Mod Marker.exe**. Click **Start BeamNG** to launch the game through Steam.
3. Drive a mod vehicle and press **Ctrl+Alt+F10** to mark its package for removal, or **Ctrl+Alt+F11** to mark the current configuration as needing work. Press the same shortcut again to undo the mark.
4. Review your saved marks in the dashboard. Select a row and click **Unmark selected** to undo a mark there.

Click the **Mod Marker** icon at the top of the game screen to see both totals or toggle either mark for the vehicle you are driving. Click anywhere outside the panel to close it. The icon is hidden in first-person views.

Marks stay in the app between sessions. Each entry shows the vehicle name, mod package path relative to the BeamNG user folder, and configuration when available. The app leaves your mod files in place.

## Settings

- **Minimize when BeamNG starts** minimizes the dashboard and restores it when the game closes.
- **Show in-game shortcut hints** displays a small strip at the top of the screen while driving. It shows the current keyboard bindings.

Both settings are enabled by default and can be changed in the dashboard.

## Troubleshooting

| Problem | What to check |
| --- | --- |
| Shortcut does nothing | Enable the add-on in the Mod Manager. To rebind it, search for **Mod Marker** under **Options > Controls**. |
| No marks appeared | Check that the dashboard uses the same BeamNG user folder as the game and mark a modded vehicle. |
| Custom BeamNG user folder | Start the launcher with **-UserFolder** followed by the path to the active user folder. |
| Package not detected | Standalone ZIPs and identifiable packages under **mods/unpacked** are supported. Some loose parts cannot be mapped to a package. |

## Source and uninstall

The Windows dashboard uses **Modmarkeerder.ps1** and **Modmarkeerder.xaml**. The launcher source is in **Launcher.cs**. The add-on source is in the [beamng directory](beamng). Repack its contents as **modmarkeerder_beamng.zip** after editing.

To uninstall, close BeamNG.drive and remove **modmarkeerder_beamng.zip** from the BeamNG user folder's **mods** directory.
