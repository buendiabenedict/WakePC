# Wake PC

A small personal iOS app for an iPhone 8 Plus (iOS 16) that turns on a Windows desktop on your home Wi-Fi. It sends a Wake-on-LAN magic packet and then checks a tiny Windows status service to confirm the PC is back online.

This project only wakes and reports the PC. It does not launch applications, control the desktop, or expose the PC to the internet.

## How it works

1. The iPhone app checks a TCP status port on the PC. If the PC is already reachable, it says so.
2. If not, the app sends a Wake-on-LAN magic packet (UDP broadcast) containing the PC's MAC address.
3. The app polls the PC's status port until the Windows service accepts a connection.
4. The app shows **PC is on** or a specific failure reason.

The PC must be on the same LAN/subnet as the iPhone. Wake-on-LAN is a local network feature; it will not work over cellular or across the internet.

## Requirements

- iPhone 8 Plus on iOS 16, connected to the same home Wi-Fi/LAN as the PC.
- Windows desktop with a wired Ethernet connection.
- BIOS/UEFI and Ethernet adapter support for Wake-on-LAN. Test wake from sleep first; full-shutdown wake is optional and must be verified separately.
- The PC should be put to **sleep** rather than shut down unless its BIOS supports wake from full shutdown. If full-shutdown wake does not work, sleep-only is the supported fallback.
- GitHub account for the Actions builds, and Sideloadly on a Windows PC to install the signed IPA.
- The iPhone must allow Local Network access when the app asks.

## Project layout

- `ios/` — SwiftUI app source and XcodeGen project definition. GitHub Actions generates the `.xcodeproj` and builds an unsigned/signing-ready IPA.
- `pc/` — Tiny .NET 8 Windows status service and installer script.
- `.github/workflows/build-ios.yml` — builds the iOS IPA on a macOS runner.
- `.github/workflows/build-pc.yml` — publishes the self-contained Windows status service.

## Quick start

### 1. Prepare the PC

1. Note the wired Ethernet IPv4 address and MAC address:
   - `ipconfig` (IPv4 Address for the Ethernet adapter)
   - `getmac /v` (physical address for the Ethernet adapter)
2. In your router, reserve that MAC address to a stable LAN IP (for example `192.168.1.50`). Keep the phone and PC on the same SSID/LAN; do not use a guest network. If the router has client isolation or broadcast suppression, disable it for this network if possible.
3. BIOS/UEFI: enable Wake on LAN / Power on by PCIe / Resume by LAN. Disable ErP Ready/Deep Sleep if it prevents wake. Exact menu names vary by motherboard; check the board manual.
4. Windows: Device Manager > Network adapters > Ethernet > Properties > Power Management: allow the device to wake the computer. Advanced tab: Wake on Magic Packet enabled; Shutdown Wake-On-Lan enabled if present. Verify with `powercfg /devicequery wake_armed`.
5. If testing full shutdown, disable Fast Startup: Control Panel > Power Options > Choose what the power buttons do > Change settings that are currently unavailable > clear Turn on fast startup. Sleep-only can leave it enabled.
6. Set the Windows network profile to Private. Do not use Public.
7. Build or download the status service and run the installer as Administrator:
   ```powershell
   .\pc\install-service.ps1 -ExePath C:\path\to\WakePcStatus.exe
   ```
   The installer creates the `WakePcStatus` service, starts it, and allows its TCP port on Private/local subnet. The default port is `47821`.
8. Confirm the service is running and that the PC answers on the status port while logged out or locked. The service starts at boot.

The installer prints the adapter and IP information. Use the Ethernet IPv4 address and MAC in the app.

### 2. Build the iOS app

Push this repository to GitHub, then run the **Build iOS IPA** workflow manually (or push a `v*` tag). Download the `WakePC-ipa` artifact.

The workflow uses a macOS runner, generates the Xcode project with XcodeGen, builds with signing disabled, and packages an IPA. The IPA is intended for Sideloadly to sign.

### 3. Install with Sideloadly

1. Install Sideloadly on a Windows PC.
2. Connect the iPhone 8 Plus by USB and trust the computer.
3. In Sideloadly, select the downloaded `WakePC.ipa`, sign with your Apple ID, and install.
4. If iOS asks, enable Developer Mode (Settings > Privacy & Security > Developer Mode).
5. Open the app and allow Local Network access when prompted.

With a free Apple ID, the app may expire after about 7 days; you will need to sign/reinstall again. A paid Apple Developer account can change that. The app's settings are stored locally and may reset on reinstall.

### 4. Configure the app

Open the app, tap **Settings**, and enter:

- **Name**: anything, e.g. Desktop.
- **IP address**: the PC's wired IPv4 address (reserved/static).
- **MAC address**: the Ethernet MAC, with or without separators.
- **Port**: `47821` (must match the status service).

Tap **Check status** while the PC is on to confirm the connection. Then put the PC to sleep and tap **Open PC**.

## Build the PC service locally (optional)

If .NET 8 SDK is installed:

```powershell
dotnet publish pc/WakePcStatus/WakePcStatus.csproj -c Release -r win-x64 --self-contained true -p:PublishSingleFile=true -p:IncludeNativeLibrariesForSelfExtract=true -o build\pc
```

Then run `install-service.ps1` with the resulting `WakePcStatus.exe`. The GitHub Actions Windows workflow can produce the same artifact without installing .NET on the PC.

## Troubleshooting

- **No response / always times out**:
  - Confirm the iPhone and PC are on the same LAN/subnet (not cellular, not a guest network).
  - Confirm the app was allowed Local Network access (Settings > Privacy & Security > Local Network).
  - Confirm the IP is the Ethernet IPv4 address and the MAC is the Ethernet MAC.
  - Confirm the service is running and listening on the configured port: `Test-NetConnection -ComputerName <pc-ip> -Port 47821`.
  - Confirm the network profile is Private and the firewall rule is enabled for Private/local subnet.
  - Confirm BIOS/UEFI and Ethernet adapter WoL settings, and that ErP/Deep Sleep is not blocking wake.
  - Test wake from sleep before testing full shutdown. If full shutdown fails, use sleep-only.
- **PC is on but the app says no response**: the status service may be stopped or the port may be blocked. Check the service and firewall; the PC may still be powered on.
- **Woke but status never responds**: the PC may still be booting; the app waits up to the configured timeout. A slow POST or a service that starts late can exceed it.
- **App backgrounded or locked**: iOS may suspend the app and stop the poll. Keep the app open/foreground while waiting; reopening it may re-check. This is a platform limitation, not a failed wake.
- **Broadcast not reaching the PC**: some routers suppress broadcasts or isolate clients. Use the same non-guest LAN, disable isolation if possible, or consider an always-on WoL proxy/smart-plug fallback.

## Security notes

- Do not port-forward this service or WoL to the internet. Keep it LAN-only.
- Wake-on-LAN is a broadcast and cannot be authenticated; any device on the same LAN can wake the PC. The status endpoint only reports reachability (optionally add a shared token later).
- The status service only handles `GET /status` and `GET /health`; it does not execute commands.
- Traffic on the home LAN is plain TCP/UDP. Use a trusted home network; do not use this on guest/public Wi-Fi.
- Do not use a smart plug to cycle power unless you have a confirmed-off check; cutting power to a running PC is dangerous.

## Repository / CI notes

- The iOS workflow is manual (`workflow_dispatch`) and tag-triggered to control macOS runner minutes. Download the IPA artifact from the run.
- The PC workflow publishes a self-contained `win-x64` executable; if the PC is ARM64, change the runtime identifier to `win-arm64` and rebuild.
- The iOS build uses XcodeGen; the generated `.xcodeproj` and `Info.plist` are not committed. Run `xcodegen generate --project ios` locally if you need a project file.
- The app is intended for personal use on a trusted home network. If you need remote access, app launching, or desktop control, that is a different architecture and threat model.
