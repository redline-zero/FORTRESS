# FORTRESS

Multi-chain self-custody wallet development project.

## Platforms
- iOS
- Windows development environment

## Planned networks
- Bitcoin
- Ethereum
- TON
- Solana
- TRON

## Security principles
- Private keys must never be sent to a server.
- Transaction details must be reviewed before signing.
- Use established cryptographic libraries.
- No mainnet transfers in development builds.
- Independent security audit required before production.

## iOS build
Install Xcode and XcodeGen on macOS:

```bash
brew install xcodegen
cd ios
xcodegen generate
xcodebuild -project FORTRESS.xcodeproj -scheme FORTRESS -sdk iphonesimulator build
```

This repository is experimental software, not a production wallet.
