
$ErrorActionPreference = "Stop"
Set-Location "C:\FORTRESS"

$cargo = ".\crates\fortress-ethereum\Cargo.toml"
$lib = ".\crates\fortress-ethereum\src\lib.rs"
$rpc = ".\crates\fortress-ethereum\src\rpc.rs"

if (!(Test-Path $cargo) -or !(Test-Path $lib)) {
    throw "fortress-ethereum crate not found"
}

# Preserve existing manifest.
$toml = Get-Content $cargo -Raw

if ($toml -notmatch '(?m)^\[dependencies\]\s*$') {
    $toml += "`r`n[dependencies]`r`n"
}

if ($toml -notmatch '(?m)^reqwest\s*=') {
    $toml += "`r`nreqwest = { version = `"0.12`", features = [`"blocking`", `"json`", `"rustls-tls`"] }`r`n"
}

if ($toml -notmatch '(?m)^serde_json\s*=') {
    $toml += "serde_json = `"1`"`r`n"
}

Set-Content $cargo $toml -Encoding UTF8

$source = @'
use reqwest::blocking::Client;
use serde_json::{json, Value};
use std::error::Error;
use std::time::Duration;

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum EthereumNetwork {
    Mainnet,
    Sepolia,
}

impl EthereumNetwork {
    pub fn chain_id(self) -> u64 {
        match self {
            Self::Mainnet => 1,
            Self::Sepolia => 11155111,
        }
    }

    pub fn name(self) -> &'static str {
        match self {
            Self::Mainnet => "Ethereum Mainnet",
            Self::Sepolia => "Ethereum Sepolia",
        }
    }
}

#[derive(Debug, Clone)]
pub struct EthBalance {
    pub address: String,
    pub wei: u128,
    pub eth: f64,
}

#[derive(Debug, Clone)]
pub struct EthereumStatus {
    pub network: EthereumNetwork,
    pub chain_id: u64,
    pub latest_block: u64,
}

pub struct EthereumRpc {
    client: Client,
    url: String,
    network: EthereumNetwork,
}

impl EthereumRpc {
    pub fn new(
        url: impl Into<String>,
        network: EthereumNetwork,
    ) -> Result<Self, Box<dyn Error>> {
        let url = url.into();

        let is_https = url.starts_with("https://");
        let is_local = url.starts_with("http://127.0.0.1:")
            || url.starts_with("http://localhost:");

        if !is_https && !is_local {
            return Err("RPC must use HTTPS, except local development RPC".into());
        }

        let client = Client::builder()
            .timeout(Duration::from_secs(15))
            .user_agent("FORTRESS-Wallet/0.1")
            .build()?;

        Ok(Self {
            client,
            url,
            network,
        })
    }

    fn call(&self, method: &str, params: Value) -> Result<Value, Box<dyn Error>> {
        let response: Value = self.client
            .post(&self.url)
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

        response.get("result")
            .cloned()
            .ok_or_else(|| "Missing JSON-RPC result".into())
    }

    pub fn verify_network(&self) -> Result<u64, Box<dyn Error>> {
        let value = self.call("eth_chainId", json!([]))?;

        let hex = value.as_str()
            .ok_or("Invalid chain ID response")?;

        let chain_id = u64::from_str_radix(
            hex.strip_prefix("0x").ok_or("Invalid chain ID hex")?,
            16,
        )?;

        if chain_id != self.network.chain_id() {
            return Err(format!(
                "Wrong network: expected {}, received {}",
                self.network.chain_id(),
                chain_id
            ).into());
        }

        Ok(chain_id)
    }

    pub fn latest_block(&self) -> Result<u64, Box<dyn Error>> {
        let value = self.call("eth_blockNumber", json!([]))?;

        let hex = value.as_str()
            .ok_or("Invalid block number response")?;

        Ok(u64::from_str_radix(
            hex.strip_prefix("0x").ok_or("Invalid block hex")?,
            16,
        )?)
    }

    pub fn balance(&self, address: &str) -> Result<EthBalance, Box<dyn Error>> {
        validate_address(address)?;

        let value = self.call(
            "eth_getBalance",
            json!([address, "latest"]),
        )?;

        let hex = value.as_str()
            .ok_or("Invalid balance response")?;

        let wei = u128::from_str_radix(
            hex.strip_prefix("0x").ok_or("Invalid balance hex")?,
            16,
        )?;

        Ok(EthBalance {
            address: address.to_string(),
            wei,
            eth: wei as f64 / 1_000_000_000_000_000_000.0,
        })
    }

    pub fn status(&self) -> Result<EthereumStatus, Box<dyn Error>> {
        let chain_id = self.verify_network()?;
        let latest_block = self.latest_block()?;

        Ok(EthereumStatus {
            network: self.network,
            chain_id,
            latest_block,
        })
    }
}

pub fn validate_address(address: &str) -> Result<(), Box<dyn Error>> {
    let value = address.strip_prefix("0x")
        .ok_or("Ethereum address must start with 0x")?;

    if value.len() != 40
        || !value.chars().all(|c| c.is_ascii_hexdigit())
    {
        return Err("Invalid Ethereum address format".into());
    }

    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn network_chain_ids() {
        assert_eq!(EthereumNetwork::Mainnet.chain_id(), 1);
        assert_eq!(EthereumNetwork::Sepolia.chain_id(), 11155111);
    }

    #[test]
    fn accepts_valid_address_format() {
        assert!(validate_address(
            "0x0000000000000000000000000000000000000001"
        ).is_ok());
    }

    #[test]
    fn rejects_invalid_address() {
        assert!(validate_address("0x1234").is_err());
        assert!(validate_address("not-an-address").is_err());
    }

    #[test]
    fn rejects_insecure_remote_rpc() {
        assert!(EthereumRpc::new(
            "http://example.com",
            EthereumNetwork::Sepolia
        ).is_err());
    }

    #[test]
    fn accepts_https_rpc() {
        assert!(EthereumRpc::new(
            "https://example.com",
            EthereumNetwork::Sepolia
        ).is_ok());
    }
}
'@

Set-Content $rpc $source -Encoding UTF8

$libText = Get-Content $lib -Raw

if ($libText -notmatch '(?m)^pub mod rpc;\s*$') {
    Add-Content $lib "`r`npub mod rpc;`r`n" -Encoding UTF8
}

cargo fmt --all
if ($LASTEXITCODE -ne 0) { throw "Formatting failed" }

cargo test -p fortress-ethereum
if ($LASTEXITCODE -ne 0) { throw "Ethereum tests failed" }

cargo check --workspace
if ($LASTEXITCODE -ne 0) { throw "Workspace check failed" }

Write-Host "FORTRESS STEP 3 ETHEREUM PASSED" -ForegroundColor Green
