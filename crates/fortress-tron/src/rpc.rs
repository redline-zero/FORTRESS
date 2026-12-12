use reqwest::blocking::Client;
use serde_json::{json, Value};
use sha2::{Digest, Sha256};
use std::time::Duration;

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum TronNetwork {
    Mainnet,
    NileTestnet,
}

impl TronNetwork {
    pub fn api_base(self) -> &'static str {
        match self {
            Self::Mainnet => "https://api.trongrid.io",
            Self::NileTestnet => "https://nile.trongrid.io",
        }
    }

    pub fn name(self) -> &'static str {
        match self {
            Self::Mainnet => "TRON Mainnet",
            Self::NileTestnet => "TRON Nile Testnet",
        }
    }
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct TronAccount {
    pub address: String,
    pub balance_sun: u64,
    pub create_time_ms: Option<u64>,
}

impl TronAccount {
    pub fn balance_trx(&self) -> String {
        format_sun(self.balance_sun)
    }
}

pub struct TronClient {
    network: TronNetwork,
    http: Client,
}

impl TronClient {
    pub fn new(network: TronNetwork) -> Result<Self, String> {
        let http = Client::builder()
            .timeout(Duration::from_secs(20))
            .user_agent("FORTRESS-Wallet/0.1")
            .build()
            .map_err(|e| format!("HTTP client error: {e}"))?;
        Ok(Self { network, http })
    }

    pub fn get_account(&self, address: &str) -> Result<TronAccount, String> {
        validate_address(address)?;
        let url = format!("{}/wallet/getaccount", self.network.api_base());
        let mut request = self
            .http
            .post(url)
            .json(&json!({"address": address, "visible": true}));

        // Optional API key for providers that require one. Keep it outside source control.
        if let Ok(key) = std::env::var("FORTRESS_TRONGRID_API_KEY") {
            if !key.trim().is_empty() {
                request = request.header("TRON-PRO-API-KEY", key.trim());
            }
        }

        let response: Value = request
            .send()
            .map_err(|e| format!("TRON request failed: {e}"))?
            .error_for_status()
            .map_err(|e| format!("TRON API HTTP error: {e}"))?
            .json()
            .map_err(|e| format!("Invalid TRON API response: {e}"))?;

        let balance_sun = response.get("balance").and_then(Value::as_u64).unwrap_or(0);
        let create_time_ms = response.get("create_time").and_then(Value::as_u64);

        Ok(TronAccount {
            address: address.to_string(),
            balance_sun,
            create_time_ms,
        })
    }

    pub fn get_balance(&self, address: &str) -> Result<String, String> {
        Ok(self.get_account(address)?.balance_trx())
    }

    pub fn network(&self) -> TronNetwork {
        self.network
    }
}

/// Validates TRON Base58Check addresses (0x41 prefix, double-SHA256 checksum).
pub fn validate_address(address: &str) -> Result<(), String> {
    let decoded = bs58::decode(address)
        .into_vec()
        .map_err(|_| "Invalid TRON Base58 address".to_string())?;
    if decoded.len() != 25 {
        return Err("Invalid TRON address length".to_string());
    }
    if decoded[0] != 0x41 {
        return Err("TRON address has an invalid network prefix".to_string());
    }

    let payload = &decoded[..21];
    let checksum = &decoded[21..];
    let first = Sha256::digest(payload);
    let second = Sha256::digest(first);
    if checksum != &second[..4] {
        return Err("Invalid TRON address checksum".to_string());
    }
    Ok(())
}

pub fn format_sun(sun: u64) -> String {
    let whole = sun / 1_000_000;
    let fraction = sun % 1_000_000;
    format!("{whole}.{fraction:06}")
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn selects_network_hosts() {
        assert_eq!(TronNetwork::Mainnet.api_base(), "https://api.trongrid.io");
        assert_eq!(
            TronNetwork::NileTestnet.api_base(),
            "https://nile.trongrid.io"
        );
    }

    #[test]
    fn formats_sun_without_float_rounding() {
        assert_eq!(format_sun(1_000_000), "1.000000");
        assert_eq!(format_sun(1), "0.000001");
        assert_eq!(format_sun(0), "0.000000");
    }

    #[test]
    fn validates_known_tron_address() {
        assert!(validate_address("T9yD14Nj9j7xAB4dbGeiX9h8unkKHxuWwb").is_ok());
    }

    #[test]
    fn rejects_bad_addresses() {
        assert!(validate_address("not-an-address").is_err());
        assert!(validate_address("T9yD14Nj9j7xAB4dbGeiX9h8unkKHxh8wB").is_err());
    }
}
