
$ErrorActionPreference = "Stop"
$Root = "C:\FORTRESS"
$Manifest = Join-Path $Root "crates\fortress-ton\Cargo.toml"
$Lib = Join-Path $Root "crates\fortress-ton\src\lib.rs"
$Source = Join-Path $Root "crates\fortress-ton\src\toncenter.rs"

if (!(Test-Path $Manifest)) { throw "TON Cargo.toml not found" }
if (!(Test-Path $Lib)) { throw "TON lib.rs not found" }

Set-Location $Root

cargo add reqwest@0.12 --features blocking,json,rustls-tls --no-default-features --manifest-path $Manifest
if ($LASTEXITCODE -ne 0) { throw "Could not add reqwest" }

cargo add serde_json@1 --manifest-path $Manifest
if ($LASTEXITCODE -ne 0) { throw "Could not add serde_json" }

$RustSource = @'
use reqwest::blocking::Client;
use serde_json::Value;
use std::time::Duration;

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum TonNetwork {
    Mainnet,
    Testnet,
}

impl TonNetwork {
    pub fn api_base(self) -> &'static str {
        match self {
            Self::Mainnet => "https://toncenter.com/api/v2",
            Self::Testnet => "https://testnet.toncenter.com/api/v2",
        }
    }
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct TonAccountInfo {
    pub address: String,
    pub balance_nanoton: u128,
    pub state: String,
}

impl TonAccountInfo {
    pub fn balance_ton(&self) -> String {
        format_nanoton(self.balance_nanoton)
    }
}

pub struct TonClient {
    network: TonNetwork,
    http: Client,
}

impl TonClient {
    pub fn new(network: TonNetwork) -> Result<Self, String> {
        let http = Client::builder()
            .timeout(Duration::from_secs(20))
            .user_agent("FORTRESS-Wallet/0.1")
            .build()
            .map_err(|e| format!("HTTP client error: {e}"))?;

        Ok(Self { network, http })
    }

    fn query_account(&self, address: &str) -> Result<TonAccountInfo, String> {
        let address = address.trim();

        if address.is_empty() || address.len() > 128 {
            return Err("Invalid TON address length".to_string());
        }

        let url = format!(
            "{}/getAddressInformation",
            self.network.api_base()
        );

        let mut request = self.http
            .get(url)
            .query(&[("address", address)]);

        // Optional API key. Never store the key in source code.
        if let Ok(key) = std::env::var("FORTRESS_TONCENTER_API_KEY") {
            if !key.trim().is_empty() {
                request = request.header("X-API-Key", key.trim());
            }
        }

        let response = request.send()
            .map_err(|e| format!("TON network request failed: {e}"))?
            .error_for_status()
            .map_err(|e| format!("TON API HTTP error: {e}"))?;

        let data: Value = response.json()
            .map_err(|e| format!("Invalid TON API response: {e}"))?;

        if data.get("ok").and_then(Value::as_bool) != Some(true) {
            let error = data.get("error")
                .and_then(Value::as_str)
                .unwrap_or("TON API rejected the request");
            return Err(error.to_string());
        }

        let result = data.get("result")
            .ok_or_else(|| "TON API response has no result".to_string())?;

        let balance_text = result.get("balance")
            .and_then(Value::as_str)
            .ok_or_else(|| "TON API response has no balance".to_string())?;

        let balance_nanoton = balance_text.parse::<u128>()
            .map_err(|_| "Invalid TON balance value".to_string())?;

        let state = result.get("state")
            .and_then(Value::as_str)
            .unwrap_or("unknown")
            .to_string();

        Ok(TonAccountInfo {
            address: address.to_string(),
            balance_nanoton,
            state,
        })
    }

    pub fn validate_address(&self, address: &str) -> Result<(), String> {
        self.query_account(address).map(|_| ())
    }

    pub fn get_account(&self, address: &str) -> Result<TonAccountInfo, String> {
        self.query_account(address)
    }

    pub fn get_balance(&self, address: &str) -> Result<String, String> {
        let account = self.get_account(address)?;
        Ok(account.balance_ton())
    }
}

pub fn format_nanoton(value: u128) -> String {
    let whole = value / 1_000_000_000;
    let fraction = value % 1_000_000_000;
    format!("{whole}.{fraction:09}")
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn formats_nanoton_without_float_rounding() {
        assert_eq!(format_nanoton(1_000_000_000), "1.000000000");
        assert_eq!(format_nanoton(1_234_567_890), "1.234567890");
        assert_eq!(format_nanoton(1), "0.000000001");
        assert_eq!(format_nanoton(0), "0.000000000");
    }

    #[test]
    fn selects_correct_network() {
        assert_eq!(
            TonNetwork::Mainnet.api_base(),
            "https://toncenter.com/api/v2"
        );
        assert_eq!(
            TonNetwork::Testnet.api_base(),
            "https://testnet.toncenter.com/api/v2"
        );
    }
}
'@

if (Test-Path $Source) {
    Copy-Item $Source "$Source.bak" -Force
}

[System.IO.File]::WriteAllText(
    $Source,
    $RustSource,
    (New-Object System.Text.UTF8Encoding($false))
)

$LibText = Get-Content $Lib -Raw
if ($LibText -notmatch 'pub mod toncenter;') {
    Add-Content -Path $Lib -Value "`r`npub mod toncenter;"
}

cargo fmt --all
if ($LASTEXITCODE -ne 0) { throw "Formatting failed" }

cargo test -p fortress-ton
if ($LASTEXITCODE -ne 0) { throw "TON tests failed" }

cargo check --workspace
if ($LASTEXITCODE -ne 0) { throw "Workspace check failed" }

Write-Host ""
Write-Host "FORTRESS STEP 6 TON PASSED" -ForegroundColor Green
