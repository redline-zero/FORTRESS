// FORTRESS module: fortress-transactions

pub fn module_name() -> &'static str {
    "fortress-transactions"
}

pub fn version() -> &'static str {
    "0.1.0"
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn module_has_name() {
        assert_eq!(module_name(), "fortress-transactions");
    }

    #[test]
    fn module_has_version() {
        assert_eq!(version(), "0.1.0");
    }
}

pub mod sandbox;
