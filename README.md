# BeamNG Mod Marker

<img src="Modmarkeerder.png" width="72" alt="BeamNG Mod Marker icon">

**Mark BeamNG.drive vehicle mods while you drive and review them in a Windows dashboard.**

[Download the latest Windows release](../../releases/latest)

## Quick start

1. Download **BeamNG-Mod-Marker-vX.Y.Z.zip** under **Assets** and extract it.
2. With BeamNG.drive closed, open **BeamNG Mod Marker.exe**. The app installs or updates the game add-on on startup. If you already have the app open when you upgrade, close and reopen it.
3. Click **Start BeamNG** to launch the game through Steam, then spawn a modded vehicle.

## Mark mods in-game

| Default shortcut | What it marks |
| --- | --- |
| **Ctrl+Alt+F10** | The vehicle's entire mod package for removal. A package can contain several vehicles or configurations. |
| **Ctrl+Alt+F11** | The current vehicle configuration as needing work or an update. |

Click the **Mod Marker** icon at the top of the game screen to see both totals. **Toggle removal mark** and **Toggle needs work mark** do the same thing as the shortcuts. Use either action again to clear its mark. Click anywhere outside the panel to close it. The icon is hidden in first-person views, where you can still use the shortcuts.

## Review saved marks

The Windows dashboard keeps your marks between sessions. Each row shows the vehicle name, package path relative to the BeamNG user folder, and configuration when available. Select a row and click **Unmark selected** to clear it. Marking a package for removal leaves its files in place for you to review.

## Settings

- **Minimize when BeamNG starts** minimizes the dashboard and restores it when the game closes.
- **Show in-game shortcut hints** displays a small strip at the top of the screen while driving. It shows the current keyboard bindings.

Both settings are enabled by default and can be changed in the dashboard.

## Troubleshooting

| Problem | What to check |
| --- | --- |
| Shortcut does nothing | Enable the add-on in the Mod Manager. To rebind it, search for **Mod Marker** under **Options > Controls**. |
| In-game icon is missing | Switch out of first person. If you just upgraded, close BeamNG and reopen the dashboard so it installs the updated add-on. |
| No marks appeared | Check that the dashboard uses the same BeamNG user folder as the game and mark a modded vehicle. |
| Custom BeamNG user folder | Start the launcher with **-UserFolder** followed by the path to the active user folder. |
| Package not detected | Standalone ZIPs and identifiable packages under **mods/unpacked** are supported. Some loose parts cannot be mapped to a package. |

## Source and uninstall

The Windows dashboard uses **Modmarkeerder.ps1** and **Modmarkeerder.xaml**. The launcher source is in **Launcher.cs**. The add-on source is in the [beamng directory](beamng). Repack its contents as **modmarkeerder_beamng.zip** after editing.

To uninstall, close BeamNG.drive and remove **modmarkeerder_beamng.zip** from the BeamNG user folder's **mods** directory.
