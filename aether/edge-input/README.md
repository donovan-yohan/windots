# Y70 Windows edge input: Windots handoff

This procedure covers the side gestures, an optional broader policy, independent bottom-edge checks, and rollback. It has not been applied on the Y70; no restarts or sign-outs were performed. See `AETHER.md` for the existing shell paths and a bounded proposal.

## Apply / status / restore

1. **Baseline:** on the actual Y70 interactive desktop, photograph the two Touch values before changing them (record the exact right-edge option if it is a picker). Test one-finger inward pulls from left, right, bottom center and the bottom taskbar/tray area. Record the observed surface, not just whether something moved. Keep native Start button and Windows key as recovery controls.
2. **Apply sides only:** Settings → Bluetooth & devices → Touch → **Touch screen edge gestures** → turn off **Swipe from the left edge of the screen** and **Swipe from the right edge of the screen**. Open Touch directly with `ms-settings:devices-touch` from Win+R.[2][13][16] Use Off/Disabled if the UI presents a list. This targets side swipe invocation, not Widgets or notification functionality. Microsoft documents separate side controls; it does not specify a restart or sign-out for them. Try physical touch directly after saving and reopen Settings to confirm persistence; this delivery does not establish exact activation latency on Y70.[2][13]
3. **Status:** with Settings reopened under the affected account, record both displayed values. On the same touchscreen, verify left no longer invokes Widgets (or another native panel), and right no longer invokes Notification Center (or any other assigned native panel); check notification access through the clock/keyboard if normally available. Do not require Win+W to open if the installation does not already expose Widgets. Separate settings evidence from the physical result.
4. **Restore sides:** return to the same Touch page under the same account, restore the exact two original selections individually, reopen Settings, and repeat the physical side checks. Leave three-/four-finger gestures and unrelated settings unchanged.[2]

No Microsoft-supported scriptable interface for these *two Settings toggles* was identified. Do not serialize undocumented Wisp/Touch preference keys or PolicyManager defaults as supported switches. Hiding the Widgets taskbar entry does not establish suppression of the separate edge entry.[3] Keep any local Settings observations private.

## Bottom edge: three paths, three separate checks

- **Start swipe**: Microsoft lists “Swipe from the bottom of the screen” as a Start entry, separate from the button and Windows key. No documented bottom-only disable/remap was found in the Touch controls or Start/taskbar policy catalogs reviewed. The side controls are not a bottom fix.[2][3][13][14][15]
- **Tablet taskbar expansion**: if the Y70 actually exposes **Personalization → Taskbar → Taskbar behaviors → Optimize taskbar for touch interactions when this device is used as a tablet**, record the original value before any separate test. Microsoft limits this option to supported 2-in-1s; switching it off removes the touch-optimized taskbar mode, not necessarily the independent Start swipe. If separately authorized, test on/off with a bottom contact, record the separate outcomes, then restore the original checkbox. If absent, mark not applicable.[3]
- **Auto-hide reveal**: a direct touch at the bottom can reveal an auto-hidden taskbar. Test an edge tap separately from a bottom-to-interior swipe. Do not enable auto-hide as a gesture suppression measure. If reveal is the issue, disabling auto-hide may stop the reveal transition by leaving the taskbar visible, costing workspace and not disabling Start swipe. Aether hover-only taskbar behavior can also change this baseline; see `AETHER.md`.[3]

## Optional broad policy — only after the scope tradeoff is accepted

On this Pro build, the documented Group Policy is **Computer Configuration → Administrative Templates → Windows Components → Edge UI → Allow edge swipe → Disabled**. It is also mapped under User Configuration, but choose one policy owner; do not stack both. The device-only MDM equivalent is `./Device/Vendor/MSFT/Policy/Config/LockDown/AllowEdgeSwipe`, integer `0` (default `1`). In the Group Policy mapping, `SOFTWARE\Policies\Microsoft\Windows\EdgeUI\AllowEdgeSwipe` is the HKLM/HKCU payload for the chosen scope; Y70's own `EdgeUI.admx` confirms class `Both`, disabled decimal `0`, enabled decimal `1`. Use Group Policy rather than ad-hoc writes, and do not override managed policy.[1][4]

Microsoft says disabled blocks **system UI from any screen edge**, not just the two sides. Its verification mentions right-edge Action Center and top-edge tablet rearrangement. The IoT write-up also mentions taskbar generally; it does **not** establish that modern Pro 25H2's bottom Start, tablet expansion, and auto-hide reveal all use the same path. Test each independently before calling this a bottom fix. The CSP docs recommend Explorer restart or reboot before verification; the IoT Group Policy instructions say restart the device. Do not schedule either silently. If there is no approved activation window, report policy configured but behavior unverified even if the registry reads `DWord 0`.[1][3][4]

**Apply:** record the original GPO setting and both hive values. Use the Group Policy Editor to set the selected policy to **Disabled**. Check the policy source/readback; after a separately approved activation window, rerun left/right/top and all bottom checks, plus Start key/button and ordinary app touch. **Restore:** return the same GPO to its exact original state (often **Not Configured**, not **Enabled**); for MDM restore the prior management state or delete the setting if originally absent. Recheck the same hive value and physical matrix after approved activation. If managed settings reappear, stop and identify the authority rather than deleting policy values.[1][4]

Do not substitute **Allow widgets = Disabled** (removes the entire Widgets experience, not just an edge entry) or **Remove Notifications and Action Center = Enabled** (removes notification history access; ADMX documentation requires reboot). Neither is justified for this gesture-only task.[6][7]

## Sources

[1] https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-lockdown
[2] https://support.microsoft.com/en-gb/windows/hardware/input-devices/touch-gestures-for-windows
[3] https://support.microsoft.com/en-us/windows/experience/personalization/customize-the-taskbar-in-windows
[4] https://learn.microsoft.com/en-us/windows/iot/iot-enterprise/customize/edge-swipe-policy
[6] https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-newsandinterests
[7] https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-admx-taskbar
[13] https://support.microsoft.com/en-us/topic/november-21-2024-kb5046732-os-builds-22621-4541-and-22631-4541-preview-81dbd3ad-5ff7-4ac1-be32-3d918458432f
[14] https://learn.microsoft.com/en-us/windows/configuration/start/policy-settings
[15] https://learn.microsoft.com/en-us/windows/configuration/taskbar/policy-settings
[16] https://learn.microsoft.com/en-us/windows/apps/develop/launch/launch-settings
