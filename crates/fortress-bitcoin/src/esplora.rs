use bitcoin::{address::NetworkUnchecked, Address, Network};
use reqwest::blocking::Client;
use serde_json::Value;
use std::time::Duration;

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum BitcoinNetwork {
    Mainnet,
    Testnet,
}

impl BitcoinNetwork {
    fn bitcoin_network(self) -> Network {
        match self {
            Self::Mainnet => Network::Bitcoin,
            Self::Testnet => Network::Testnet,
        }
    }

    fn api_base(self) -> &'static str {
        match self {
            Self::Mainnet => "https://mempool.space/api",
            Self::Testnet => "https://mempool.space/testnet/api",
        }
    }
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct BitcoinBalance {
    pub confirmed_sats: u64,
    pub unconfirmed_sats: i64,
}

impl BitcoinBalance {
    pub fn confirmed_btc(&self) -> String {
        format_sats(self.confirmed_sats)
    }
}

pub struct BitcoinClient {
    network: BitcoinNetwork,
    http: Client,
}

impl BitcoinClient {
    pub fn new(network: BitcoinNetwork) -> Result<Self, String> {
        let http = Client::builder()
            .timeout(Duration::from_secs(15))
            .user_agent("FORTRESS-Wallet/0.1")
            .build()
            .map_err(|e| format!("HTTP client error: {e}"))?;

        Ok(Self { network, http })
    }

    pub fn validate_address(&self, input: &str) -> Result<String, String> {
        let parsed: Address<NetworkUnchecked> = input
            .parse()
            .map_err(|_| "Invalid Bitcoin address".to_string())?;

        parsed
            .require_network(self.network.bitcoin_network())
            .map(|address| address.to_string())
            .map_err(|_| "Address belongs to a different Bitcoin network".to_string())
    }

    pub fn get_address_balance(&self, input: &str) -> Result<BitcoinBalance, String> {
        let address = self.validate_address(input)?;
        let url = format!("{}/address/{}", self.network.api_base(), address);

        let response = self
            .http
            .get(url)
            .send()
            .map_err(|e| format!("Network request failed: {e}"))?
            .error_for_status()
            .map_err(|e| format!("Explorer returned an error: {e}"))?;

        let data: Value = response
            .json()
            .map_err(|e| format!("Invalid explorer response: {e}"))?;

        let chain_funded = read_stat(&data, "chain_stats", "funded_txo_sum")?;
        let chain_spent = read_stat(&data, "chain_stats", "spent_txo_sum")?;
        let mempool_funded = read_stat(&data, "mempool_stats", "funded_txo_sum")?;
        let mempool_spent = read_stat(&data, "mempool_stats", "spent_txo_sum")?;

        let pending = (mempool_funded as i128) - (mempool_spent as i128);
        let unconfirmed_sats = i64::try_from(pending)
            .map_err(|_| "Unconfirmed balance is out of range".to_string())?;

        Ok(BitcoinBalance {
            confirmed_sats: chain_funded.saturating_sub(chain_spent),
            unconfirmed_sats,
        })
    }
}

fn read_stat(data: &Value, section: &str, field: &str) -> Result<u64, String> {
    data.get(section)
        .and_then(|v| v.get(field))
        .and_then(Value::as_u64)
        .ok_or_else(|| format!("Missing explorer field: {section}.{field}"))
}

pub fn format_sats(sats: u64) -> String {
    let whole = sats / 100_000_000;
    let fraction = sats % 100_000_000;
    format!("{whole}.{fraction:08}")
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn formats_satoshis_without_float_rounding() {
        assert_eq!(format_sats(100_000_000), "1.00000000");
        assert_eq!(format_sats(123_456_789), "1.23456789");
        assert_eq!(format_sats(1), "0.00000001");
    }

    #[test]
    fn selects_correct_explorer() {
        assert_eq!(
            BitcoinNetwork::Mainnet.api_base(),
            "https://mempool.space/api"
        );
        assert_eq!(
            BitcoinNetwork::Testnet.api_base(),
            "https://mempool.space/testnet/api"
        );
    }

    #[test]
    fn selects_correct_bitcoin_network() {
        assert_eq!(BitcoinNetwork::Mainnet.bitcoin_network(), Network::Bitcoin);
        assert_eq!(BitcoinNetwork::Testnet.bitcoin_network(), Network::Testnet);
    }
}
