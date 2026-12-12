//! Password-encrypted local vault container (Argon2id + AES-256-GCM).
//! This is a storage primitive, not a complete platform key-management solution.
use argon2::{Algorithm, Argon2, Params, Version};
use rand::{rngs::OsRng, RngCore};
use zeroize::Zeroize;

const MAGIC: &[u8; 4] = b"FRT1";
const SALT_LEN: usize = 16;
const MIN_PASSWORD_BYTES: usize = 10;

#[derive(Debug, PartialEq, Eq)]
pub enum VaultError {
    PasswordTooShort,
    InvalidFormat,
    KeyDerivationFailed,
    EncryptionFailed,
    DecryptionFailed,
}

/// Output layout: magic(4) || salt(16) || nonce(12) || ciphertext+tag.
pub fn encrypt_with_password(password: &str, plaintext: &[u8]) -> Result<Vec<u8>, VaultError> {
    if password.as_bytes().len() < MIN_PASSWORD_BYTES {
        return Err(VaultError::PasswordTooShort);
    }
    let mut salt = [0u8; SALT_LEN];
    OsRng.fill_bytes(&mut salt);
    let mut key = [0u8; 32];
    derive_key(password, &salt, &mut key)?;
    let encrypted = crate::encrypt(&key, plaintext).map_err(|_| VaultError::EncryptionFailed);
    key.zeroize();
    let encrypted = encrypted?;
    let mut output = Vec::with_capacity(MAGIC.len() + salt.len() + encrypted.len());
    output.extend_from_slice(MAGIC);
    output.extend_from_slice(&salt);
    output.extend_from_slice(&encrypted);
    Ok(output)
}

pub fn decrypt_with_password(password: &str, payload: &[u8]) -> Result<Vec<u8>, VaultError> {
    if password.as_bytes().len() < MIN_PASSWORD_BYTES {
        return Err(VaultError::PasswordTooShort);
    }
    if payload.len() < MAGIC.len() + SALT_LEN + 12 + 16 || &payload[..4] != MAGIC {
        return Err(VaultError::InvalidFormat);
    }
    let salt = &payload[4..4 + SALT_LEN];
    let encrypted = &payload[4 + SALT_LEN..];
    let mut key = [0u8; 32];
    derive_key(password, salt, &mut key)?;
    let decrypted = crate::decrypt(&key, encrypted).map_err(|_| VaultError::DecryptionFailed);
    key.zeroize();
    decrypted
}

fn derive_key(password: &str, salt: &[u8], output: &mut [u8; 32]) -> Result<(), VaultError> {
    let params =
        Params::new(65_536, 3, 1, Some(32)).map_err(|_| VaultError::KeyDerivationFailed)?;
    let argon2 = Argon2::new(Algorithm::Argon2id, Version::V0x13, params);
    argon2
        .hash_password_into(password.as_bytes(), salt, output)
        .map_err(|_| VaultError::KeyDerivationFailed)
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn password_vault_round_trip() {
        let encrypted = encrypt_with_password("test-password-123", b"FORTRESS test vault").unwrap();
        assert_eq!(&encrypted[..4], MAGIC);
        assert_eq!(
            decrypt_with_password("test-password-123", &encrypted).unwrap(),
            b"FORTRESS test vault"
        );
    }
    #[test]
    fn wrong_password_is_rejected() {
        let encrypted = encrypt_with_password("test-password-123", b"secret").unwrap();
        assert!(decrypt_with_password("another-password", &encrypted).is_err());
    }
    #[test]
    fn tampering_is_rejected() {
        let mut encrypted = encrypt_with_password("test-password-123", b"secret").unwrap();
        let last = encrypted.len() - 1;
        encrypted[last] ^= 0x80;
        assert!(decrypt_with_password("test-password-123", &encrypted).is_err());
    }
    #[test]
    fn rejects_short_password() {
        assert_eq!(
            encrypt_with_password("short", b"x"),
            Err(VaultError::PasswordTooShort)
        );
    }
}
