import SwiftUI

struct ContentView: View {
    @State private var selectedTab = 0

    var body: some View {
        TabView(selection: $selectedTab) {
            WalletView()
                .tabItem {
                    Label("Wallet", systemImage: "wallet.pass")
                }
                .tag(0)

            SendView()
                .tabItem {
                    Label("Send", systemImage: "arrow.up.right")
                }
                .tag(1)

            SecurityView()
                .tabItem {
                    Label("Security", systemImage: "lock.shield")
                }
                .tag(2)
        }
        .tint(.cyan)
    }
}

struct WalletView: View {
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("FORTRESS")
                            .font(.largeTitle.bold())
                            .tracking(3)

                        Text("SELF-CUSTODY WALLET")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .tracking(2)
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Text("TOTAL BALANCE")
                            .font(.caption)
                            .foregroundStyle(.secondary)

                        Text("Test environment")
                            .font(.title2.bold())

                        Text("Live balances are not connected")
                            .font(.caption)
                            .foregroundStyle(.orange)
                    }
                    .padding()
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(.white.opacity(0.06))
                    .clipShape(RoundedRectangle(cornerRadius: 18))

                    Text("SUPPORTED NETWORKS")
                        .font(.caption.bold())
                        .foregroundStyle(.secondary)

                    ForEach(WalletAsset.supported) { asset in
                        HStack {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(asset.name).font(.headline)
                                Text(asset.network)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }

                            Spacer()

                            Text(asset.symbol)
                                .font(.headline)
                                .foregroundStyle(.cyan)
                        }
                        .padding()
                        .background(.white.opacity(0.05))
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                    }

                    Text("Development build. No real funds.")
                        .font(.caption)
                        .foregroundStyle(.orange)
                }
                .padding()
            }
            .navigationBarHidden(true)
        }
    }
}

struct SendView: View {
    @State private var address = ""
    @State private var amount = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("Transaction") {
                    TextField("Recipient address", text: $address)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()

                    TextField("Amount", text: $amount)
                        .keyboardType(.decimalPad)
                }

                Section {
                    Label(
                        "Mainnet transfers are disabled",
                        systemImage: "lock.fill"
                    )
                    .foregroundStyle(.orange)

                    Text("Transaction creation, network verification and signing must be implemented and independently audited before real transfers are enabled.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                Section {
                    Button("Send") {}
                        .disabled(true)
                }
            }
            .navigationTitle("Send")
        }
    }
}

struct SecurityView: View {
    var body: some View {
        NavigationStack {
            List {
                Section("FORTRESS security") {
                    status("Private keys sent to server", "No")
                    status("Transaction review", "Required")
                    status("Mainnet transfers", "Disabled")
                    status("Independent audit", "Pending")
                }

                Section("Cryptography") {
                    status("AES-256-GCM module", "Implemented in Rust")
                    status("SHA-256 module", "Implemented in Rust")
                    status("Post-quantum integration", "Not implemented")
                }

                Section {
                    Text("These are development status indicators, not a security certification.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Security")
        }
    }

    private func status(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title)
            Spacer()
            Text(value)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.trailing)
        }
    }
}
