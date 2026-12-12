// FORTRESS module: fortress-bitcoin

pub fn module_name() -> &'static str {
    "fortress-bitcoin"
}

pub fn version() -> &'static str {
    "0.1.0"
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn module_has_name() {
        assert_eq!(module_name(), "fortress-bitcoin");
    }

    #[test]
    fn module_has_version() {
        assert_eq!(version(), "0.1.0");
    }
}

pub mod esplora;
