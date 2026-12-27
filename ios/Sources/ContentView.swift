import Foundation
import SwiftUI
import UIKit

struct ContentView: View {
    @ObservedObject var settings: SettingsStore

    @State private var status: Status = .idle
    @State private var isWorking = false
    @State private var showingSettings = false
    @State private var lastUpdated: Date?

    enum Status: Equatable {
        case idle
        case checking
        case waking
        case alreadyOnline
        case online
        case failed(String)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    header
                    actionButton
                    statusCard
                    networkInfo
                    diagnostics
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(24)
            }
            .navigationTitle("Wake PC")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        showingSettings = true
                    } label: {
                        Label("Settings", systemImage: "gearshape")
                    }
                    .accessibilityLabel("Settings")
                }
            }
            .sheet(isPresented: $showingSettings) {
                NavigationStack {
                    SettingsView(settings: settings)
                }
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Turn on your desktop from home")
                .font(.largeTitle.bold())
            Text("The app sends a Wake-on-LAN packet and waits for your PC to answer.")
                .font(.body)
                .foregroundStyle(.secondary)
        }
    }

    private var actionButton: some View {
        Button(action: wakePC) {
            HStack(spacing: 12) {
                Image(systemName: isWorking ? "hourglass" : "power")
                Text(isWorking ? "Working..." : "Open PC")
                    .font(.title3.weight(.bold))
                Spacer()
            }
            .padding(18)
            .background(
                Color.accentColor.opacity(isWorking ? 0.55 : 1),
                in: RoundedRectangle(cornerRadius: 18)
            )
            .foregroundStyle(.white)
        }
        .buttonStyle(.plain)
        .disabled(isWorking || !settings.isConfigured)
        .opacity(isWorking || !settings.isConfigured ? 0.6 : 1)
        .accessibilityLabel("Open PC")
        .accessibilityHint(isWorking ? "Waiting for the PC to respond" : "Send a wake packet and check the PC status")
    }

    private var statusCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .font(.title2)
                    .frame(width: 36, alignment: .center)
                Text(title)
                    .font(.headline)
                Spacer()
            }
            Text(detail)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            if let lastUpdated {
                Text("Last checked: \(lastUpdated.formatted(date: .abbreviated, time: .standard))")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .background(Color(UIColor.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 18))
        .overlay {
            RoundedRectangle(cornerRadius: 18)
                .strokeBorder(Color.secondary.opacity(0.2), lineWidth: 1)
        }
    }

    private var networkInfo: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Network")
                .font(.footnote.weight(.semibold))
            if let phone = NetworkInfo.primaryIPv4() {
                Text("iPhone: \(phone.address)/\(phone.prefix)")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            } else {
                Text("iPhone: no Wi-Fi IPv4 address. Connect to home Wi-Fi.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            Text("PC: \(settings.ip.isEmpty ? "not set" : settings.ip) — port \(settings.port)")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }

    private var diagnostics: some View {
        DisclosureGroup("When it does not work") {
            VStack(alignment: .leading, spacing: 10) {
                Label("Same LAN", systemImage: "wifi")
                Text("The iPhone and PC must be on the same non-guest network, and the PC must be wired Ethernet.")
                    .foregroundStyle(.secondary)
                Label("Local Network", systemImage: "lock.shield")
                Text("Allow Local Network access if the app prompts. If you denied it, enable it in Settings > Privacy & Security > Local Network.")
                    .foregroundStyle(.secondary)
                Label("PC settings", systemImage: "desktopcomputer")
                Text("Use the Ethernet IPv4 and MAC. The Windows status service must be running and the port must be allowed on Private.")
                    .foregroundStyle(.secondary)
                Label("Wake", systemImage: "power")
                Text("Test wake from sleep first. Full-shutdown wake depends on the BIOS/UEFI; if it does not work, use sleep.")
                    .foregroundStyle(.secondary)
            }
            .font(.footnote)
            .padding(.top, 8)
        }
        .font(.footnote)
    }

    private var icon: String {
        switch status {
        case .idle:
            return "desktop.arrow.left"
        case .checking:
            return "circle.circle"
        case .waking:
            return "moon.stars"
        case .alreadyOnline, .online:
            return "checkmark.circle.fill"
        case .failed:
            return "exclamationmark.triangle.fill"
        }
    }

    private var title: String {
        switch status {
        case .idle:
            return "Ready"
        case .checking:
            return "Checking PC"
        case .waking:
            return "Waking PC"
        case .alreadyOnline:
            return "Already on"
        case .online:
            return "PC is on"
        case .failed(let message):
            return message
        }
    }

    private var detail: String {
        switch status {
        case .idle:
            return "Enter the PC's IP and MAC in settings."
        case .checking:
            return "Trying the status port..."
        case .waking:
            return "Waiting for the PC to respond. Keep this app open."
        case .alreadyOnline:
            return "The PC answered on its status port."
        case .online:
            return "The PC is awake and reachable."
        case .failed(let message):
            return message
        }
    }

    private func wakePC() {
        guard !isWorking else { return }
        guard settings.isConfigured, let mac = settings.parsedMAC else {
            status = .failed("Enter a valid PC IP address and MAC address in settings.")
            return
        }
        guard let phone = NetworkInfo.primaryIPv4() else {
            status = .failed("No Wi-Fi address found. Connect the iPhone to home Wi-Fi.")
            return
        }
        guard NetworkInfo.sameSubnet(pcIP: settings.ip, phoneIP: phone.address, prefix: phone.prefix) else {
            status = .failed("The iPhone is not on the same subnet as the PC (\(settings.ip)). Connect to home Wi-Fi.")
            return
        }

        isWorking = true
        status = .checking
        lastUpdated = nil

        Task {
            defer { isWorking = false }

            if await StatusClient.isOnline(ip: settings.ip, port: settings.port, timeout: 2.0) {
                status = .alreadyOnline
                lastUpdated = Date()
                return
            }

            status = .waking
            var sentAny = false
            let destinations = WakeTargets.destinations(
                pcIP: settings.ip,
                phoneIP: phone.address,
                prefix: phone.prefix
            )

            for destination in destinations {
                for port in [9, 7] {
                    for _ in 0..<3 {
                        if WakeSender.send(mac: mac, host: destination, port: port) {
                            sentAny = true
                        }
                        try? await Task.sleep(nanoseconds: 200_000_000)
                    }
                }
            }

            guard sentAny else {
                status = .failed("Could not send the wake packet. Allow Local Network access and try again.")
                lastUpdated = Date()
                return
            }

            let deadline = Date().addingTimeInterval(TimeInterval(min(max(settings.timeoutSeconds, 30), 600)))
            while Date() < deadline {
                try? await Task.sleep(nanoseconds: 2_000_000_000)
                if await StatusClient.isOnline(ip: settings.ip, port: settings.port, timeout: 2.0) {
                    status = .online
                    lastUpdated = Date()
                    return
                }
            }

            status = .failed("The PC did not respond on the status port. It may still be booting, may be asleep/off, or the status service/firewall may be unavailable. Check the PC and try again.")
            lastUpdated = Date()
        }
    }
}
