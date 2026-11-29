# Shell trial status

| Run | Observation | Verdict |
| --- | --- | --- |
| Stock Windows, loaded | 120 one-second samples after pausing Wallpaper Engine. Median GPU utilization 99%, board power 423.56 W, CPU utilization 41.47%, and system memory in use 61,015 MiB. | Excluded from idle comparison. Local GPU workloads were active. |
| Stellaria 1.2.0 | Release checksum and GitHub attestation verified. Win tap and Alt+Space opened the launcher. The user reported border rendering issues and retired it after the usability trial. The uninstaller removed its three sign-in tasks and restored the Windows taskbar. | Uninstalled at the end of the trial. |
| Aether 2.2.0 | The checksum-verified release was installed with Caelestia. At initial trial setup, sign-in launch and the AetherWM add-on were off. Quickshell crashed once at first launch and restarted automatically. The dashboard then opened and closed through IPC, and a Windows dialog moved freely. | Reached usability testing. This records the initial trial, not current settings. |
| Gameplay, sleep and wake | Deferred while the PC was running another GPU workload and no candidate shell had qualified. | Pending. |

No comparable performance samples were collected across the shells. The daily tools were checked on stock Windows.

For that Aether release, **Aether Shell** in Start launches the shell; `Caelestia.exe --stop` from the Aether install folder ends the session. In the trial configuration, Win+A opened the dashboard and tapping Win opened the launcher. Windows retained its saved background when Wallpaper Engine was disabled at sign-in.

During the Stellaria trial the helper reported conflicts for Win+Alt+P and Win+Alt+K (session menu and shortcut sheet). Command Palette kept its own Win+Space binding.

Raw samples, hardware details, application backups and the decision log stay local. Run the [trial plan](trial-plan.md) when background GPU work is quiet. Run an actual offline game workload and preserve the same settings across all three desktop states.
