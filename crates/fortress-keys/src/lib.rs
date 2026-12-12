use std::fmt;
use zeroize::Zeroize;

/// Container for sensitive bytes.
/// Debug output never reveals the contents.
pub struct SecretBytes {
    bytes: Vec<u8>,
}

#[derive(Debug, PartialEq, Eq)]
pub enum KeyError {
    EmptySecret,
}

impl SecretBytes {
    /// Creates a secret container from non-empty bytes.
    pub fn new(bytes: Vec<u8>) -> Result<Self, KeyError> {
        if bytes.is_empty() {
            return Err(KeyError::EmptySecret);
        }

        Ok(Self { bytes })
    }

    /// Provides temporary read-only access to the secret.
    pub fn with_bytes<R>(&self, operation: impl FnOnce(&[u8]) -> R) -> R {
        operation(&self.bytes)
    }

    /// Returns the length without revealing the secret.
    pub fn len(&self) -> usize {
        self.bytes.len()
    }

    pub fn is_empty(&self) -> bool {
        self.bytes.is_empty()
    }
}

impl Drop for SecretBytes {
    fn drop(&mut self) {
        self.bytes.zeroize();
    }
}

impl fmt::Debug for SecretBytes {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        f.debug_struct("SecretBytes")
            .field("contents", &"[REDACTED]")
            .field("length", &self.bytes.len())
            .finish()
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn creates_secret() {
        let secret = SecretBytes::new(vec![1, 2, 3, 4]).unwrap();
        assert_eq!(secret.len(), 4);
    }

    #[test]
    fn rejects_empty_secret() {
        assert_eq!(
            SecretBytes::new(vec![]).err(),
            Some(KeyError::EmptySecret)
        );
    }

    #[test]
    fn allows_scoped_read_access() {
        let secret = SecretBytes::new(vec![10, 20, 30]).unwrap();

        let sum = secret.with_bytes(|bytes| {
            bytes.iter().map(|value| *value as u32).sum::<u32>()
        });

        assert_eq!(sum, 60);
    }

    #[test]
    fn debug_does_not_show_secret() {
        let secret = SecretBytes::new(vec![11, 22, 33]).unwrap();
        let output = format!("{:?}", secret);

        assert!(output.contains("REDACTED"));
        assert!(!output.contains("11, 22, 33"));
    }
}

// FORTRESS module version
pub fn version() -> &'static str {
    "0.1.0"
}
