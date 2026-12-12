import Foundation

struct WalletAsset: Identifiable {
    let id: String
    let name: String
    let symbol: String
    let network: String

    static let supported: [WalletAsset] = [
        .init(id: "btc", name: "Bitcoin", symbol: "BTC", network: "Bitcoin"),
        .init(id: "eth", name: "Ethereum", symbol: "ETH", network: "Ethereum"),
        .init(id: "ton", name: "Toncoin", symbol: "TON", network: "TON"),
        .init(id: "sol", name: "Solana", symbol: "SOL", network: "Solana"),
        .init(id: "trx", name: "TRON", symbol: "TRX", network: "TRON")
    ]
}
