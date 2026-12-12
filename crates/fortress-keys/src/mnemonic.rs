//! BIP-39 recovery phrase helpers. Never log or print returned phrases/seeds.
use crate::SecretBytes;
use bip39::{Language, Mnemonic};

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum MnemonicError {
    GenerationFailed,
    InvalidPhrase,
}

/// Generates a 12-word English BIP-39 recovery phrase using the OS RNG.
/// The caller must display it once in a private recovery flow and must never log it.
pub fn generate_recovery_phrase() -> Result<String, MnemonicError> {
    Mnemonic::generate_in(Language::English, 12)
        .map(|m| m.to_string())
        .map_err(|_| MnemonicError::GenerationFailed)
}

/// Validates the BIP-39 word list and checksum without returning secret material.
pub fn validate_recovery_phrase(phrase: &str) -> bool {
    Mnemonic::parse_in(Language::English, phrase).is_ok()
}

/// Derives the 64-byte BIP-39 seed. The result is held in the zeroizing secret container.
pub fn derive_seed(phrase: &str, passphrase: &str) -> Result<SecretBytes, MnemonicError> {
    let mnemonic =
        Mnemonic::parse_in(Language::English, phrase).map_err(|_| MnemonicError::InvalidPhrase)?;
    SecretBytes::new(mnemonic.to_seed(passphrase).to_vec())
        .map_err(|_| MnemonicError::InvalidPhrase)
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn generated_phrase_is_valid_bip39() {
        let phrase = generate_recovery_phrase().unwrap();
        assert_eq!(phrase.split_whitespace().count(), 12);
        assert!(validate_recovery_phrase(&phrase));
    }
    #[test]
    fn rejects_invalid_phrase() {
        assert!(!validate_recovery_phrase("not a valid recovery phrase"));
        assert!(derive_seed("not a valid recovery phrase", "").is_err());
    }
    #[test]
    fn derives_64_byte_seed_without_printing_it() {
        let phrase = "abandon abandon abandon abandon abandon abandon abandon abandon abandon abandon abandon about";
        let seed = derive_seed(phrase, "").unwrap();
        assert_eq!(seed.len(), 64);
        assert!(format!("{:?}", seed).contains("REDACTED"));
    }
}
