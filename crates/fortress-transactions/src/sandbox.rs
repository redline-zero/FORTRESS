//! Transaction construction/review simulator. It never signs or broadcasts transactions.
use fortress_core::wallet::{Chain, Network};
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct TransactionDraft {
    pub chain: Chain,
    pub network: Network,
    pub from: String,
    pub to: String,
    pub amount_base_units: u128,
    pub fee_base_units: u128,
}
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct TransactionReview {
    pub chain: Chain,
    pub network: Network,
    pub from: String,
    pub to: String,
    pub amount_base_units: u128,
    pub fee_base_units: u128,
    pub total_debit_base_units: u128,
}
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct SimulationReceipt {
    pub accepted: bool,
    pub network: Network,
    pub message: &'static str,
}
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum TransactionError {
    MainnetBroadcastDisabled,
    EmptyAddress,
    ZeroAmount,
    AmountOverflow,
}
pub fn review(draft: &TransactionDraft) -> Result<TransactionReview, TransactionError> {
    if draft.from.trim().is_empty() || draft.to.trim().is_empty() {
        return Err(TransactionError::EmptyAddress);
    }
    if draft.amount_base_units == 0 {
        return Err(TransactionError::ZeroAmount);
    }
    let total = draft
        .amount_base_units
        .checked_add(draft.fee_base_units)
        .ok_or(TransactionError::AmountOverflow)?;
    Ok(TransactionReview {
        chain: draft.chain,
        network: draft.network,
        from: draft.from.clone(),
        to: draft.to.clone(),
        amount_base_units: draft.amount_base_units,
        fee_base_units: draft.fee_base_units,
        total_debit_base_units: total,
    })
}
/// Local simulation only: no RPC request, signature, or network broadcast occurs.
pub fn simulate(review: &TransactionReview) -> Result<SimulationReceipt, TransactionError> {
    if review.network != Network::Testnet {
        return Err(TransactionError::MainnetBroadcastDisabled);
    }
    Ok(SimulationReceipt {
        accepted: true,
        network: review.network,
        message: "LOCAL SIMULATION ONLY — no transaction was signed or sent",
    })
}
#[cfg(test)]
mod tests {
    use super::*;
    fn draft(network: Network) -> TransactionDraft {
        TransactionDraft {
            chain: Chain::Ethereum,
            network,
            from: "0xfrom".into(),
            to: "0xto".into(),
            amount_base_units: 100,
            fee_base_units: 3,
        }
    }
    #[test]
    fn review_calculates_total_with_integer_arithmetic() {
        assert_eq!(
            review(&draft(Network::Testnet))
                .unwrap()
                .total_debit_base_units,
            103
        );
    }
    #[test]
    fn testnet_simulation_is_local_only() {
        let receipt = simulate(&review(&draft(Network::Testnet)).unwrap()).unwrap();
        assert!(receipt.accepted);
        assert!(receipt
            .message
            .contains("no transaction was signed or sent"));
    }
    #[test]
    fn mainnet_simulation_is_blocked() {
        let r = review(&draft(Network::Mainnet)).unwrap();
        assert_eq!(
            simulate(&r),
            Err(TransactionError::MainnetBroadcastDisabled)
        );
    }
    #[test]
    fn zero_amount_is_rejected() {
        let mut d = draft(Network::Testnet);
        d.amount_base_units = 0;
        assert_eq!(review(&d), Err(TransactionError::ZeroAmount));
    }
}
