fn main() {
    println!("==================================");
    println!("          FORTRESS WALLET");
    println!("==================================");
    println!("Version: 0.1.0");
    println!("Platform: Windows");
    println!("Mode: DEVELOPMENT ONLY");
    println!();

    println!("Core:         {}", fortress_core::module_name());
    println!("Crypto:       {}", fortress_crypto::module_name());
    println!("Keys:         {}", fortress_keys::version());
    println!("Storage:      {}", fortress_storage::module_name());
    println!("Transactions: {}", fortress_transactions::module_name());
    println!("Network:      {}", fortress_network::module_name());
    println!("Bitcoin:      {}", fortress_bitcoin::module_name());
    println!("Ethereum:     {}", fortress_ethereum::module_name());
    println!("TON:          {}", fortress_ton::module_name());
    println!("Solana:       {}", fortress_solana::module_name());
    println!("TRON:         {}", fortress_tron::module_name());

    println!();
    println!("FORTRESS foundation loaded.");
    println!("Blockchain operations are not enabled yet.");
}
