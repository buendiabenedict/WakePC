import Foundation
import SwiftUI

struct SettingsView: View {
    @ObservedObject var settings: SettingsStore
    @Environment(\.dismiss) private var dismiss

    @State private var checkMessage: String?
    @State private var isChecking = false

    var body: some View {
        NavigationStack {
            Form {
                Section("PC") {
                    TextField("Name", text: $settings.name)
                    TextField("IP address", text: $settings.ip)
                        .keyboardType(.numbersAndPunctuation)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    TextField("MAC address", text: $settings.mac)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    TextField("Port", value: $settings.port, format: .number)
                        .keyboardType(.numberPad)
                    Stepper(
                        "Timeout: \(settings.timeoutSeconds) seconds",
                        value: $settings.timeoutSeconds,
                        in: 30...600,
                        step: 30
                    )
                }

                Section("Status") {
                    Text(settings.isConfigured ? "Configured." : "Enter a valid IP, MAC, and port.")
                        .font(.footnote)
                        .foregroundStyle(settings.isConfigured ? Color.secondary : Color.red)

                    Button(isChecking ? "Checking..." : "Check status") {
                        checkStatus()
                    }
                    .disabled(isChecking)

                    if let checkMessage {
                        Text(checkMessage)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }

                Section("About") {
                    Text("The app sends a Wake-on-LAN packet to the MAC address and polls the PC's status port. Use the wired Ethernet adapter, not Wi-Fi.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    Text("Settings save automatically.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
        }
    }

    private func checkStatus() {
        guard settings.isConfigured else {
            checkMessage = "Enter a valid IP, MAC, and port."
            return
        }

        isChecking = true
        checkMessage = "Checking..."

        Task {
            defer { isChecking = false }
            let online = await StatusClient.isOnline(ip: settings.ip, port: settings.port, timeout: 2.0)
            checkMessage = online ? "The PC is online." : "The PC is not responding. It may be off, asleep, or the service/firewall may be unavailable."
        }
    }
}
