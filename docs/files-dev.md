# Set up Files Dev with Aether

Use the [Files fork](https://github.com/donovan-yohan/Files/tree/perf/daily-browsing) with the `FilesDev` package and `files-dev.exe` alias. The sidebar color fix is in local build `4.3.4.7`.

1. Close Files Dev.
2. From the windots checkout, run this command in PowerShell 7.

   ```powershell
   .\files\Apply-Setup.ps1
   ```

3. If AetherWM is running, reload its Hyprland configuration or restart AetherWM. Aether Shell reloads its own keybinds when the file changes.
4. Press **Win+E** to open Files Dev. Check the sidebar and font. Open **Open Windots Project in Files** from Start to verify the project shortcut.

The script merges [the appearance settings](../files/appearance.json) into Files Dev and uses the copy of Google Sans Flex bundled with Aether. It routes the Aether Shell shortcut through `files-dev:`. AetherWM has a separate shortcut and can intercept Win+E when it runs. The script updates `$fileManager` when the AetherWM config uses the standard `$mainMod, E, exec, $fileManager` binding. For a custom binding, set its command to `explorer.exe files-dev:`.

Before replacing an existing file, the script puts a copy under `%LOCALAPPDATA%\windots\backups`. Close Files Dev and restore those copies to undo the setup. Reload AetherWM after restoring its configuration.
