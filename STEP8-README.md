# FORTRESS Step 8 patch

This patch adds **read-only account and balance queries** for Solana and TRON.

## Added

- Solana Mainnet and Devnet JSON-RPC client:
  - Base58 address validation (32 decoded bytes)
  - `getBalance`
  - `getAccountInfo`
  - integer lamport formatting
- TRON Mainnet and Nile Testnet account client:
  - Base58Check address validation (0x41 prefix and double-SHA256 checksum)
  - account balance in SUN and exact TRX string formatting
  - optional `FORTRESS_TRONGRID_API_KEY` environment variable

## Apply on Windows

1. Extract the ZIP contents into the root of your existing `C:\FORTRESS` folder.
2. Open PowerShell in `C:\FORTRESS`.
3. Run:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\APPLY-FORTRESS-STEP8.ps1
```

The installer backs up each existing file under `backups\step8-<timestamp>` before replacing it. It then runs formatting, focused tests and a workspace check.

## Important limits

This is **not a complete wallet** and does not create keys, derive addresses, sign transactions, or send funds. The RPC methods are read-only. Public RPC providers may rate-limit requests or change access requirements. Do not enter seed phrases or private keys into RPC settings. Keep testing on public test networks or local simulation; mainnet access here is read-only.
