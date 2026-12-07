# BeamNG Mod Marker

<img src="beamng/mod_info/MODMARKER/icon.png" width="72" alt="BeamNG Mod Marker icon">

Mark vehicle mod ZIPs for deletion or review directly in BeamNG.drive.

## Install

1. Download **beamng_mod_marker.zip** from [Releases](../../releases/latest).
2. With BeamNG closed, place the ZIP in your BeamNG user folder's **mods** directory. Keep it zipped. When upgrading, remove the previous Mod Marker ZIP from **mods** so BeamNG loads only the current package.
3. Start BeamNG normally and make sure **BeamNG Mod Marker** is enabled in the Mod Manager.

## Mark and review mods

Click the Mod Marker icon centered at the top of the screen in an external camera view. The panel shows both pending counts and actions for the vehicle you are controlling.

- **Mark for deletion** queues the vehicle's ZIP for permanent deletion at normal game exit.
- **Mark as needing work** queues the ZIP for a move into **mods/needs-work** at normal game exit. BeamNG scans this folder on the next launch.
- **Return to original folder on exit** is available for a ZIP in Needs work when the original folder was recorded. For older packages with an unknown origin, **Move to mods on exit** returns the ZIP to the main **mods** directory.
- **Undo current vehicle mark** clears the current vehicle's pending action. The button is enabled when its package is marked.
- **View marked mods and shortcuts** expands the panel to show the vehicle names, an **Undo** button for each entry, and the current keyboard bindings.
- **Show ZIP filename** expands the filename for the current vehicle or a marked entry.

Click outside the panel to close it. The icon is hidden in first-person views. The shortcuts remain available there.

| Default shortcut | Action |
| --- | --- |
| **Ctrl+Alt+F10** | Mark the current ZIP for deletion or undo its deletion mark |
| **Ctrl+Alt+F11** | Mark the current ZIP as needing work or undo its needs-work mark |

## What happens on exit

A mark applies to the whole ZIP, which may contain several vehicles or configurations. Each ZIP can have one pending action at a time. ZIPs that changed since marking, moves that would overwrite a ZIP, and failed file operations stay queued with an explanation in the list. An interrupted or crashed session keeps saved marks for review when you next play.

The supported targets are vehicle packages stored as ZIPs in the active BeamNG user folder's **mods** directory. Built-in vehicles, loose files, and unpacked mods are excluded. Marks from the former Windows dashboard were review notes and are ignored by this version.

## Source and uninstall

The [beamng directory](beamng) contains the add-on source. To build it, zip that directory's **contents** as **beamng_mod_marker.zip**. The resulting ZIP should start with **lua**, **scripts**, **settings**, and **mod_info** at its root.

To uninstall, close BeamNG and remove **beamng_mod_marker.zip** from the user folder's **mods** directory.
