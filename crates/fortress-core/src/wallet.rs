//! Shared wallet domain models used by desktop and mobile front ends.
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
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Account {
    pub id: String,
    pub chain: Chain,
    pub network: Network,
    pub label: String,
    pub address: String,
}
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Asset {
    pub chain: Chain,
    pub symbol: String,
    pub name: String,
    pub decimals: u8,
    pub contract: Option<String>,
}
/// Amounts stay as integer base units encoded as decimal strings; never use f64 for money.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Balance {
    pub account_id: String,
    pub asset: Asset,
    pub base_units: String,
    pub last_updated_unix: Option<u64>,
}
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Portfolio {
    pub active_network: Network,
    pub accounts: Vec<Account>,
    pub balances: Vec<Balance>,
}
impl Portfolio {
    pub fn new(active_network: Network) -> Self {
        Self {
            active_network,
            accounts: Vec::new(),
            balances: Vec::new(),
        }
    }
    pub fn set_network(&mut self, network: Network) {
        self.active_network = network;
    }
    pub fn visible_accounts(&self) -> impl Iterator<Item = &Account> {
        self.accounts
            .iter()
            .filter(move |a| a.network == self.active_network)
    }
    pub fn add_account(&mut self, account: Account) -> Result<(), &'static str> {
        if account.id.trim().is_empty() || account.address.trim().is_empty() {
            return Err("account id and address are required");
        }
        if self.accounts.iter().any(|a| a.id == account.id) {
            return Err("duplicate account id");
        }
        self.accounts.push(account);
        Ok(())
    }
}
#[cfg(test)]
mod tests {
    use super::*;
    fn account(id: &str, network: Network) -> Account {
        Account {
            id: id.into(),
            chain: Chain::Ethereum,
            network,
            label: "Test".into(),
            address: "0x0000000000000000000000000000000000000001".into(),
        }
    }
    #[test]
    fn network_switch_filters_accounts_without_deleting_them() {
        let mut p = Portfolio::new(Network::Testnet);
        p.add_account(account("sep", Network::Testnet)).unwrap();
        p.add_account(account("eth", Network::Mainnet)).unwrap();
        assert_eq!(p.visible_accounts().count(), 1);
        p.set_network(Network::Mainnet);
        assert_eq!(p.visible_accounts().next().unwrap().id, "eth");
        assert_eq!(p.accounts.len(), 2);
    }
    #[test]
    fn duplicate_account_is_rejected() {
        let mut p = Portfolio::new(Network::Testnet);
        p.add_account(account("same", Network::Testnet)).unwrap();
        assert!(p.add_account(account("same", Network::Mainnet)).is_err());
    }
}
