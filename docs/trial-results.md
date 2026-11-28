# Shell trial status

| Run | Observation | Verdict |
| --- | --- | --- |
| Stock Windows, loaded | 120 one-second samples after pausing Wallpaper Engine. Median GPU utilization 99%, board power 423.56 W, CPU utilization 41.47%, and system memory in use 61,015 MiB. | Excluded from idle comparison. Local GPU workloads were active. |
| Stellaria 1.2.0 | Release checksum and GitHub attestation verified. The next normal launch reached setup. The helper and Zebar are running, and the helper logged launcher opens from both the Windows key and Alt+Space. The three sign-in tasks are disabled during the trial. | Current-session trial running. Timing, cross-monitor placement and restore checks pending. |
| Aether 2.2.0 | Release checksum verified. The unsigned setup attempt did not reach the installer while SmartScreen was present. | Held. |
| Gameplay, sleep and wake | Deferred while the PC was running another GPU workload and no candidate shell had qualified. | Pending. |

No shell performance ranking was established. The daily tools were checked on stock Windows. Stellaria is now running for the first usability trial.

Use **Stellaria - Restore the taskbar** in Start to return to the stock taskbar. The shortcut exists on the test machine. Verify the full restore path before enabling sign-in startup.

The helper reported conflicts for Win+Alt+P and Win+Alt+K. These affect Stellaria's session menu and shortcut sheet. Its separate Win tap and Alt+Space launcher events were logged. Command Palette keeps its own Win+Space binding.

Raw samples, hardware details, application backups and the decision log stay local. Run the [trial plan](trial-plan.md) when background GPU work is quiet. Run an actual offline game workload and preserve the same settings across all three desktop states.
