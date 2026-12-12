use std::fmt;

#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash)]
pub enum Chain {
    Bitcoin,
    Ethereum,
    Ton,
    Solana,
    Tron,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash)]
pub enum Network {
    Mainnet,
    Testnet,
}

#[derive(Debug, Clone, Copy)]
pub struct NetworkProfile {
    pub chain: Chain,
    pub network: Network,
    pub name: &'static str,
    pub chain_id: Option<u64>,
    pub rpc_env: &'static str,
    pub explorer: &'static str,
}

impl NetworkProfile {
    pub fn rpc_url(&self) -> Result<String, NetworkError> {
        std::env::var(self.rpc_env).map_err(|_| NetworkError::MissingRpc(self.rpc_env))
    }
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub enum NetworkError {
    MissingRpc(&'static str),
    UnsupportedProfile,
    InvalidRpc,
}

impl fmt::Display for NetworkError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Self::MissingRpc(name) => write!(f, "RPC environment variable is missing: {name}"),
            Self::UnsupportedProfile => write!(f, "Unsupported chain/network profile"),
            Self::InvalidRpc => write!(f, "RPC URL must use HTTPS"),
        }
    }
}

impl std::error::Error for NetworkError {}

pub const PROFILES: &[NetworkProfile] = &[
    NetworkProfile {
        chain: Chain::Bitcoin,
        network: Network::Mainnet,
        name: "Bitcoin Mainnet",
        chain_id: None,
        rpc_env: "FORTRESS_BTC_MAINNET_RPC",
        explorer: "https://mempool.space",
    },
    NetworkProfile {
        chain: Chain::Bitcoin,
        network: Network::Testnet,
        name: "Bitcoin Testnet",
        chain_id: None,
        rpc_env: "FORTRESS_BTC_TESTNET_RPC",
        explorer: "https://mempool.space/testnet",
    },
    NetworkProfile {
        chain: Chain::Ethereum,
        network: Network::Mainnet,
        name: "Ethereum Mainnet",
        chain_id: Some(1),
        rpc_env: "FORTRESS_ETH_MAINNET_RPC",
        explorer: "https://etherscan.io",
    },
    NetworkProfile {
        chain: Chain::Ethereum,
        network: Network::Testnet,
        name: "Ethereum Sepolia",
        chain_id: Some(11155111),
        rpc_env: "FORTRESS_ETH_SEPOLIA_RPC",
        explorer: "https://sepolia.etherscan.io",
    },
    NetworkProfile {
        chain: Chain::Ton,
        network: Network::Mainnet,
        name: "TON Mainnet",
        chain_id: None,
        rpc_env: "FORTRESS_TON_MAINNET_RPC",
        explorer: "https://tonviewer.com",
    },
    NetworkProfile {
        chain: Chain::Ton,
        network: Network::Testnet,
        name: "TON Testnet",
        chain_id: None,
        rpc_env: "FORTRESS_TON_TESTNET_RPC",
        explorer: "https://testnet.tonviewer.com",
    },
    NetworkProfile {
        chain: Chain::Solana,
        network: Network::Mainnet,
        name: "Solana Mainnet",
        chain_id: None,
        rpc_env: "FORTRESS_SOL_MAINNET_RPC",
        explorer: "https://explorer.solana.com",
    },
    NetworkProfile {
        chain: Chain::Solana,
        network: Network::Testnet,
        name: "Solana Devnet",
        chain_id: None,
        rpc_env: "FORTRESS_SOL_DEVNET_RPC",
        explorer: "https://explorer.solana.com/?cluster=devnet",
    },
    NetworkProfile {
        chain: Chain::Tron,
        network: Network::Mainnet,
        name: "TRON Mainnet",
        chain_id: None,
        rpc_env: "FORTRESS_TRX_MAINNET_RPC",
        explorer: "https://tronscan.org",
    },
    NetworkProfile {
        chain: Chain::Tron,
        network: Network::Testnet,
        name: "TRON Nile",
        chain_id: None,
        rpc_env: "FORTRESS_TRX_NILE_RPC",
        explorer: "https://nile.tronscan.org",
    },
];

pub fn profile(chain: Chain, network: Network) -> Result<&'static NetworkProfile, NetworkError> {
    PROFILES
        .iter()
        .find(|p| p.chain == chain && p.network == network)
        .ok_or(NetworkError::UnsupportedProfile)
}

pub fn validate_rpc_url(url: &str) -> Result<(), NetworkError> {
    if url.starts_with("https://") {
        Ok(())
    } else {
        Err(NetworkError::InvalidRpc)
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn all_ten_profiles_exist() {
        assert_eq!(PROFILES.len(), 10);
    }

    #[test]
    fn ethereum_networks_have_correct_chain_ids() {
        assert_eq!(
            profile(Chain::Ethereum, Network::Mainnet).unwrap().chain_id,
            Some(1)
        );
        assert_eq!(
            profile(Chain::Ethereum, Network::Testnet).unwrap().chain_id,
            Some(11155111)
        );
    }

    #[test]
    fn all_chains_have_both_modes() {
        for chain in [
            Chain::Bitcoin,
            Chain::Ethereum,
            Chain::Ton,
            Chain::Solana,
            Chain::Tron,
        ] {
            assert!(profile(chain, Network::Mainnet).is_ok());
            assert!(profile(chain, Network::Testnet).is_ok());
        }
    }

    #[test]
    fn rejects_insecure_rpc() {
        assert!(validate_rpc_url("http://example.com").is_err());
        assert!(validate_rpc_url("https://example.com").is_ok());
    }
}

pub fn module_name() -> &'static str {
    "fortress-network"
}

pub mod market;
