
$ErrorActionPreference = "Stop"
Set-Location C:\FORTRESS

$manifest = @'
[package]
name = "fortress-storage"
version.workspace = true
edition.workspace = true
license.workspace = true

[dependencies]
aes-gcm = "0.10"
rand = "0.8"
'@

Set-Content ".\crates\fortress-storage\Cargo.toml" $manifest -Encoding UTF8

$source = @'
use aes_gcm::{
    aead::{Aead, KeyInit},
    Aes256Gcm, Nonce,
};
use rand::{rngs::OsRng, RngCore};
use std::fs;
use std::path::Path;

const NONCE_SIZE: usize = 12;

#[derive(Debug)]
pub enum StorageError {
    InvalidKey,
    EncryptionFailed,
    DecryptionFailed,
    InvalidFile,
    Io(std::io::Error),
}

impl From<std::io::Error> for StorageError {
    fn from(error: std::io::Error) -> Self {
        Self::Io(error)
    }
}

pub fn module_name() -> &'static str {
    "fortress-storage"
}

/// Encrypts bytes with AES-256-GCM.
/// A fresh random nonce is generated for each operation.
pub fn encrypt(key: &[u8; 32], plaintext: &[u8]) -> Result<Vec<u8>, StorageError> {
    let cipher = Aes256Gcm::new_from_slice(key)
        .map_err(|_| StorageError::InvalidKey)?;

    let mut nonce_bytes = [0u8; NONCE_SIZE];
    OsRng.fill_bytes(&mut nonce_bytes);

    let ciphertext = cipher
        .encrypt(Nonce::from_slice(&nonce_bytes), plaintext)
        .map_err(|_| StorageError::EncryptionFailed)?;

    let mut output = Vec::with_capacity(NONCE_SIZE + ciphertext.len());
    output.extend_from_slice(&nonce_bytes);
    output.extend_from_slice(&ciphertext);

    Ok(output)
}

/// Decrypts data produced by encrypt().
pub fn decrypt(key: &[u8; 32], encrypted: &[u8]) -> Result<Vec<u8>, StorageError> {
    if encrypted.len() < NONCE_SIZE {
        return Err(StorageError::InvalidFile);
    }

    let cipher = Aes256Gcm::new_from_slice(key)
        .map_err(|_| StorageError::InvalidKey)?;

    let (nonce_bytes, ciphertext) = encrypted.split_at(NONCE_SIZE);

    cipher
        .decrypt(Nonce::from_slice(nonce_bytes), ciphertext)
        .map_err(|_| StorageError::DecryptionFailed)
}

/// Saves encrypted bytes to a local file.
pub fn save_encrypted(
    path: &Path,
    key: &[u8; 32],
    plaintext: &[u8],
) -> Result<(), StorageError> {
    let encrypted = encrypt(key, plaintext)?;
    fs::write(path, encrypted)?;
    Ok(())
}

/// Reads and decrypts a local file.
pub fn load_encrypted(
    path: &Path,
    key: &[u8; 32],
) -> Result<Vec<u8>, StorageError> {
    let encrypted = fs::read(path)?;
    decrypt(key, &encrypted)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn encrypt_decrypt_round_trip() {
        let key = [42u8; 32];
        let message = b"FORTRESS test data";

        let encrypted = encrypt(&key, message).unwrap();
        let decrypted = decrypt(&key, &encrypted).unwrap();

        assert_eq!(decrypted, message);
    }

    #[test]
    fn different_encryptions_use_different_nonces() {
        let key = [42u8; 32];

        let first = encrypt(&key, b"test").unwrap();
        let second = encrypt(&key, b"test").unwrap();

        assert_ne!(&first[..NONCE_SIZE], &second[..NONCE_SIZE]);
    }

    #[test]
    fn modified_data_is_rejected() {
        let key = [42u8; 32];
        let mut encrypted = encrypt(&key, b"secret").unwrap();

        let last = encrypted.len() - 1;
        encrypted[last] ^= 1;

        assert!(decrypt(&key, &encrypted).is_err());
    }

    #[test]
    fn wrong_key_is_rejected() {
        let key1 = [1u8; 32];
        let key2 = [2u8; 32];

        let encrypted = encrypt(&key1, b"test").unwrap();

        assert!(decrypt(&key2, &encrypted).is_err());
    }
}
'@

Set-Content ".\crates\fortress-storage\src\lib.rs" $source -Encoding UTF8

Write-Host "FORTRESS storage module updated." -ForegroundColor Green
