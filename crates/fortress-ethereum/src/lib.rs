// FORTRESS module: fortress-ethereum

pub fn module_name() -> &'static str {
    "fortress-ethereum"
}

pub fn version() -> &'static str {
    "0.1.0"
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn module_has_name() {
        assert_eq!(module_name(), "fortress-ethereum");
    }

    #[test]
    fn module_has_version() {
        assert_eq!(version(), "0.1.0");
    }
}

pub mod rpc;

pub mod token;
