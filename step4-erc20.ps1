
$ErrorActionPreference = "Stop"
Set-Location "C:\FORTRESS"

$cargo = ".\crates\fortress-ethereum\Cargo.toml"
$lib = ".\crates\fortress-ethereum\src\lib.rs"
$token = ".\crates\fortress-ethereum\src\token.rs"

if (!(Test-Path $cargo) -or !(Test-Path $lib)) {
    throw "Ethereum crate not found"
}

# Safely add dependencies to the existing [dependencies] section.
$toml = Get-Content $cargo -Raw

if ($toml -notmatch '(?m)^\[dependencies\]\s*$') {
    $toml += "`r`n[dependencies]`r`n"
}

foreach ($dep in @(
    'reqwest = { version = "0.12", features = ["blocking", "json", "rustls-tls"] }',
    'serde_json = "1"'
)) {
    $name = ($dep -split '\s*=')[0]
    if ($toml -notmatch "(?m)^$([regex]::Escape($name))\s*=") {
        $toml = [regex]::Replace(
            $toml,
            '(?m)^\[dependencies\]\s*$',
            "[dependencies]`r`n$dep",
            1
        )
    }
}

Set-Content $cargo $toml -Encoding UTF8

$source = @'
use crate::rpc::{validate_address, EthereumNetwork};
use reqwest::blocking::Client;
use serde_json::{json, Value};
use std::error::Error;
use std::time::Duration;

const USDT_ADDRESS: &str =
    "0xdAC17F958D2ee523a2206206994597C13D831ec7";

const USDC_ADDRESS: &str =
    "0xA0b86991c6218b36c1d19D4a2e9Eb0cE3606eB48";

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Erc20Token {
    Usdt,
    Usdc,
}

impl Erc20Token {
    pub fn symbol(self) -> &'static str {
        match self {
            Self::Usdt => "USDT",
            Self::Usdc => "USDC",
        }
    }

    pub fn name(self) -> &'static str {
        match self {
            Self::Usdt => "Tether USD",
            Self::Usdc => "USD Coin",
        }
    }

    pub fn contract(self) -> &'static str {
        match self {
            Self::Usdt => USDT_ADDRESS,
            Self::Usdc => USDC_ADDRESS,
        }
    }

    pub fn decimals(self) -> u32 {
        6
    }
}

#[derive(Debug, Clone)]
pub struct TokenBalance {
    pub symbol: String,
    pub name: String,
    pub contract: String,
    pub wallet_address: String,
    pub raw_balance: String,
    pub decimals: u32,
    pub display_balance: String,
}

pub struct Erc20Client {
    http: Client,
    rpc_url: String,
    network: EthereumNetwork,
}

impl Erc20Client {
    pub fn new(
        rpc_url: impl Into<String>,
        network: EthereumNetwork,
    ) -> Result<Self, Box<dyn Error>> {
        let rpc_url = rpc_url.into();

        let secure = rpc_url.starts_with("https://");
        let local = rpc_url.starts_with("http://127.0.0.1:")
            || rpc_url.starts_with("http://localhost:");

        if !secure && !local {
            return Err("RPC must use HTTPS, except local development RPC".into());
        }

        let client = Client::builder()
            .timeout(Duration::from_secs(15))
            .user_agent("FORTRESS-Wallet/0.1")
            .build()?;

        let instance = Self {
            http: client,
            rpc_url,
            network,
        };

        instance.verify_network()?;
        Ok(instance)
    }

    fn call(
        &self,
        method: &str,
        params: Value,
    ) -> Result<String, Box<dyn Error>> {
        let response: Value = self.http
            .post(&self.rpc_url)
            .json(&json!({
                "jsonrpc": "2.0",
                "id": 1,
                "method": method,
                "params": params
            }))
            .send()?
            .error_for_status()?
            .json()?;

        if let Some(error) = response.get("error") {
            return Err(format!("Ethereum RPC error: {error}").into());
        }

        let result = response
            .get("result")
            .and_then(Value::as_str)
            .ok_or("Missing RPC result")?;

        Ok(result.to_string())
    }

    pub fn verify_network(&self) -> Result<(), Box<dyn Error>> {
        let value = self.call("eth_chainId", json!([]))?;

        let chain_id = u64::from_str_radix(
            value.strip_prefix("0x").ok_or("Invalid chain ID")?,
            16,
        )?;

        if chain_id != self.network.chain_id() {
            return Err(format!(
                "Wrong Ethereum network: expected {}, got {}",
                self.network.chain_id(),
                chain_id
            ).into());
        }

        Ok(())
    }

    fn eth_call(
        &self,
        contract: &str,
        data: &str,
    ) -> Result<String, Box<dyn Error>> {
        self.call(
            "eth_call",
            json!([
                {
                    "to": contract,
                    "data": data
                },
                "latest"
            ]),
        )
    }

    pub fn fetch_balance(
        &self,
        token: Erc20Token,
        wallet: &str,
    ) -> Result<TokenBalance, Box<dyn Error>> {
        validate_address(wallet)?;

        // These predefined issuer contracts are Ethereum Mainnet tokens.
        if self.network != EthereumNetwork::Mainnet {
            return Err(
                "Official USDT/USDC contracts in this list are Mainnet only. \
                 Sepolia needs separate test-token contracts.".into()
            );
        }

        let contract = token.contract();

        // ERC-20 decimals(): 0x313ce567
        let decimals_hex = self.eth_call(contract, "0x313ce567")?;
        let decimals = decode_u32(&decimals_hex)?;

        if decimals != token.decimals() {
            return Err(format!(
                "Unexpected {} decimals: {}",
                token.symbol(),
                decimals
            ).into());
        }

        // ERC-20 balanceOf(address): 0x70a08231
        let address = wallet.strip_prefix("0x").ok_or("Invalid address")?;
        let data = format!("0x70a08231{:0>64}", address.to_lowercase());

        let balance_hex = self.eth_call(contract, &data)?;
        let raw = decode_u128(&balance_hex)?;

        Ok(TokenBalance {
            symbol: token.symbol().to_string(),
            name: token.name().to_string(),
            contract: contract.to_string(),
            wallet_address: wallet.to_string(),
            raw_balance: raw.to_string(),
            decimals,
            display_balance: format_units(raw, decimals)?,
        })
    }
}

fn decode_u128(value: &str) -> Result<u128, Box<dyn Error>> {
    let hex = value.strip_prefix("0x").ok_or("Invalid hex result")?;
    if hex.is_empty() {
        return Err("Empty RPC result".into());
    }
    Ok(u128::from_str_radix(hex, 16)?)
}

fn decode_u32(value: &str) -> Result<u32, Box<dyn Error>> {
    let hex = value.strip_prefix("0x").ok_or("Invalid hex result")?;
    let tail = if hex.len() > 8 {
        &hex[hex.len() - 8..]
    } else {
        hex
    };
    Ok(u32::from_str_radix(tail, 16)?)
}

fn format_units(raw: u128, decimals: u32) -> Result<String, Box<dyn Error>> {
    if decimals > 18 {
        return Err("Unsupported token decimal count".into());
    }

    let divisor = 10u128.checked_pow(decimals)
        .ok_or("Decimal overflow")?;

    let whole = raw / divisor;
    let fraction = raw % divisor;

    if decimals == 0 {
        return Ok(whole.to_string());
    }

    let mut fractional = format!("{:0width$}", fraction, width = decimals as usize);

    while fractional.ends_with('0') {
        fractional.pop();
    }

    if fractional.is_empty() {
        Ok(whole.to_string())
    } else {
        Ok(format!("{whole}.{fractional}"))
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn official_token_metadata() {
        assert_eq!(Erc20Token::Usdt.symbol(), "USDT");
        assert_eq!(Erc20Token::Usdc.symbol(), "USDC");
        assert_eq!(Erc20Token::Usdt.decimals(), 6);
        assert_eq!(Erc20Token::Usdc.decimals(), 6);
    }

    #[test]
    fn contract_addresses_are_valid() {
        assert!(validate_address(USDT_ADDRESS).is_ok());
        assert!(validate_address(USDC_ADDRESS).is_ok());
    }

    #[test]
    fn formats_token_balances() {
        assert_eq!(format_units(1_250_000, 6).unwrap(), "1.25");
        assert_eq!(format_units(10_000_000, 6).unwrap(), "10");
        assert_eq!(format_units(1, 6).unwrap(), "0.000001");
    }

    #[test]
    fn rejects_too_many_decimals() {
        assert!(format_units(100, 19).is_err());
    }
}
'@

Set-Content $token $source -Encoding UTF8

$libText = Get-Content $lib -Raw
if ($libText -notmatch '(?m)^pub mod token;\s*$') {
    Add-Content $lib "`r`npub mod token;`r`n" -Encoding UTF8
}

cargo fmt --all
if ($LASTEXITCODE -ne 0) { throw "Formatting failed" }

cargo test -p fortress-ethereum
if ($LASTEXITCODE -ne 0) { throw "Ethereum tests failed" }

cargo check --workspace
if ($LASTEXITCODE -ne 0) { throw "Workspace check failed" }

Write-Host "FORTRESS STEP 4 ERC20 PASSED" -ForegroundColor Green
