// FORTRESS module: fortress-solana

pub fn module_name() -> &'static str {
    "fortress-solana"
}

pub fn version() -> &'static str {
    "0.1.0"
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn module_has_name() {
        assert_eq!(module_name(), "fortress-solana");
    }

    #[test]
    fn module_has_version() {
        assert_eq!(version(), "0.1.0");
    }
}

pub mod rpc;
