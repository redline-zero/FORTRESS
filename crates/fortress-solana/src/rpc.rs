use reqwest::blocking::Client;
use serde_json::{json, Value};
use std::time::Duration;

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum SolanaNetwork {
    Mainnet,
    Devnet,
}

impl SolanaNetwork {
    pub fn rpc_url(self) -> &'static str {
        match self {
            Self::Mainnet => "https://api.mainnet-beta.solana.com",
            Self::Devnet => "https://api.devnet.solana.com",
        }
    }

    pub fn name(self) -> &'static str {
        match self {
            Self::Mainnet => "Solana Mainnet",
            Self::Devnet => "Solana Devnet",
        }
    }
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct SolanaBalance {
    pub address: String,
    pub lamports: u64,
}

impl SolanaBalance {
    pub fn sol(&self) -> String {
        format_lamports(self.lamports)
    }
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct SolanaAccountInfo {
    pub address: String,
    pub lamports: u64,
    pub owner: String,
    pub executable: bool,
}

pub struct SolanaClient {
    network: SolanaNetwork,
    http: Client,
}

impl SolanaClient {
    pub fn new(network: SolanaNetwork) -> Result<Self, String> {
        let http = Client::builder()
            .timeout(Duration::from_secs(20))
            .user_agent("FORTRESS-Wallet/0.1")
            .build()
            .map_err(|e| format!("HTTP client error: {e}"))?;
        Ok(Self { network, http })
    }

    fn call(&self, method: &str, params: Value) -> Result<Value, String> {
        let response: Value = self
            .http
            .post(self.network.rpc_url())
            .json(&json!({
                "jsonrpc": "2.0",
                "id": 1,
                "method": method,
                "params": params
            }))
            .send()
            .map_err(|e| format!("Solana RPC request failed: {e}"))?
            .error_for_status()
            .map_err(|e| format!("Solana RPC HTTP error: {e}"))?
            .json()
            .map_err(|e| format!("Invalid Solana RPC response: {e}"))?;

        if let Some(error) = response.get("error") {
            return Err(format!("Solana RPC error: {error}"));
        }
        response
            .get("result")
            .cloned()
            .ok_or_else(|| "Solana RPC response has no result".to_string())
    }

    pub fn get_balance(&self, address: &str) -> Result<SolanaBalance, String> {
        validate_address(address)?;
        let result = self.call("getBalance", json!([address, {"commitment":"confirmed"}]))?;
        let lamports = result
            .get("value")
            .and_then(Value::as_u64)
            .ok_or_else(|| "Solana RPC returned an invalid lamport balance".to_string())?;
        Ok(SolanaBalance {
            address: address.to_string(),
            lamports,
        })
    }

    pub fn get_account_info(&self, address: &str) -> Result<SolanaAccountInfo, String> {
        validate_address(address)?;
        let result = self.call(
            "getAccountInfo",
            json!([address, {"encoding":"base64", "commitment":"confirmed"}]),
        )?;
        let value = result
            .get("value")
            .ok_or_else(|| "Missing account value".to_string())?;
        if value.is_null() {
            return Err("Solana account does not exist on this network".to_string());
        }
        let lamports = value
            .get("lamports")
            .and_then(Value::as_u64)
            .ok_or_else(|| "Invalid account lamports".to_string())?;
        let owner = value
            .get("owner")
            .and_then(Value::as_str)
            .ok_or_else(|| "Invalid account owner".to_string())?
            .to_string();
        let executable = value
            .get("executable")
            .and_then(Value::as_bool)
            .ok_or_else(|| "Invalid executable flag".to_string())?;
        Ok(SolanaAccountInfo {
            address: address.to_string(),
            lamports,
            owner,
            executable,
        })
    }

    pub fn network(&self) -> SolanaNetwork {
        self.network
    }
}

pub fn validate_address(address: &str) -> Result<(), String> {
    let decoded = bs58::decode(address)
        .into_vec()
        .map_err(|_| "Invalid Solana base58 address".to_string())?;
    if decoded.len() != 32 {
        return Err("Solana address must decode to exactly 32 bytes".to_string());
    }
    Ok(())
}

pub fn format_lamports(lamports: u64) -> String {
    let whole = lamports / 1_000_000_000;
    let fraction = lamports % 1_000_000_000;
    format!("{whole}.{fraction:09}")
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn network_urls_are_selected() {
        assert_eq!(
            SolanaNetwork::Mainnet.rpc_url(),
            "https://api.mainnet-beta.solana.com"
        );
        assert_eq!(
            SolanaNetwork::Devnet.rpc_url(),
            "https://api.devnet.solana.com"
        );
    }

    #[test]
    fn formats_lamports_without_float_rounding() {
        assert_eq!(format_lamports(1_000_000_000), "1.000000000");
        assert_eq!(format_lamports(1), "0.000000001");
        assert_eq!(format_lamports(0), "0.000000000");
    }

    #[test]
    fn validates_system_program_address() {
        assert!(validate_address("11111111111111111111111111111111").is_ok());
    }

    #[test]
    fn rejects_invalid_addresses() {
        assert!(validate_address("not-an-address").is_err());
        assert!(validate_address("1111").is_err());
    }
}
