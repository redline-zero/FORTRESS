
$ErrorActionPreference = "Stop"
Set-Location "C:\FORTRESS"

$cargo = ".\crates\fortress-network\Cargo.toml"
$lib = ".\crates\fortress-network\src\lib.rs"
$market = ".\crates\fortress-network\src\market.rs"

if (!(Test-Path $cargo) -or !(Test-Path $lib)) {
    throw "FORTRESS network module not found"
}

# Add dependencies without replacing existing entries.
$toml = Get-Content $cargo -Raw

if ($toml -notmatch '(?m)^\[dependencies\]\s*$') {
    $toml += "`r`n[dependencies]`r`n"
}

if ($toml -notmatch '(?m)^reqwest\s*=') {
    $toml += "`r`nreqwest = { version = `"0.12`", features = [`"blocking`", `"json`", `"rustls-tls`"] }`r`n"
}
if ($toml -notmatch '(?m)^serde\s*=') {
    $toml += "serde = { version = `"1`", features = [`"derive`"] }`r`n"
}

Set-Content $cargo $toml -Encoding UTF8

$source = @'
use reqwest::blocking::Client;
use serde::Deserialize;
use std::error::Error;

const API: &str = "https://api.coingecko.com/api/v3";

#[derive(Debug, Clone, Copy)]
pub enum MarketAsset {
    Bitcoin,
    Ethereum,
    Ton,
    Solana,
    Tron,
}

impl MarketAsset {
    pub fn coin_id(self) -> &'static str {
        match self {
            Self::Bitcoin => "bitcoin",
            Self::Ethereum => "ethereum",
            Self::Ton => "the-open-network",
            Self::Solana => "solana",
            Self::Tron => "tron",
        }
    }

    pub fn symbol(self) -> &'static str {
        match self {
            Self::Bitcoin => "BTC",
            Self::Ethereum => "ETH",
            Self::Ton => "TON",
            Self::Solana => "SOL",
            Self::Tron => "TRX",
        }
    }
}

#[derive(Debug, Clone)]
pub struct PricePoint {
    pub timestamp_ms: u64,
    pub price_usd: f64,
}

#[derive(Debug, Clone)]
pub struct MarketQuote {
    pub asset: MarketAsset,
    pub price_usd: f64,
    pub change_24h_percent: Option<f64>,
}

#[derive(Debug, Clone)]
pub struct MarketChart {
    pub asset: MarketAsset,
    pub prices: Vec<PricePoint>,
}

#[derive(Deserialize)]
struct SimplePriceResponse {
    #[serde(flatten)]
    coins: std::collections::HashMap<String, CoinPrice>,
}

#[derive(Deserialize)]
struct CoinPrice {
    usd: f64,
    usd_24h_change: Option<f64>,
}

#[derive(Deserialize)]
struct ChartResponse {
    prices: Vec<[f64; 2]>,
}

pub struct FreeMarketClient {
    http: Client,
}

impl FreeMarketClient {
    pub fn new() -> Result<Self, Box<dyn Error>> {
        Ok(Self {
            http: Client::builder()
                .user_agent("FORTRESS-Wallet/0.1")
                .build()?,
        })
    }

    pub fn quote(&self, asset: MarketAsset) -> Result<MarketQuote, Box<dyn Error>> {
        let response: SimplePriceResponse = self.http
            .get(format!("{API}/simple/price"))
            .query(&[
                ("ids", asset.coin_id()),
                ("vs_currencies", "usd"),
                ("include_24hr_change", "true"),
            ])
            .send()?
            .error_for_status()?
            .json()?;

        let price = response.coins
            .get(asset.coin_id())
            .ok_or("Price not found")?;

        Ok(MarketQuote {
            asset,
            price_usd: price.usd,
            change_24h_percent: price.usd_24h_change,
        })
    }

    pub fn chart(
        &self,
        asset: MarketAsset,
        days: u32,
    ) -> Result<MarketChart, Box<dyn Error>> {
        if days == 0 || days > 365 {
            return Err("Free chart period must be between 1 and 365 days".into());
        }

        let response: ChartResponse = self.http
            .get(format!("{API}/coins/{}/market_chart", asset.coin_id()))
            .query(&[
                ("vs_currency", "usd"),
                ("days", &days.to_string()),
            ])
            .send()?
            .error_for_status()?
            .json()?;

        let prices = response.prices
            .into_iter()
            .filter_map(|point| {
                let timestamp = point[0];
                let price = point[1];

                if timestamp.is_finite()
                    && price.is_finite()
                    && timestamp >= 0.0
                    && price >= 0.0
                {
                    Some(PricePoint {
                        timestamp_ms: timestamp as u64,
                        price_usd: price,
                    })
                } else {
                    None
                }
            })
            .collect();

        Ok(MarketChart { asset, prices })
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn five_assets_exist() {
        assert_eq!(MarketAsset::Bitcoin.symbol(), "BTC");
        assert_eq!(MarketAsset::Ethereum.symbol(), "ETH");
        assert_eq!(MarketAsset::Ton.symbol(), "TON");
        assert_eq!(MarketAsset::Solana.symbol(), "SOL");
        assert_eq!(MarketAsset::Tron.symbol(), "TRX");
    }
}
'@

Set-Content $market $source -Encoding UTF8

$libText = Get-Content $lib -Raw
if ($libText -notmatch '(?m)^pub mod market;\s*$') {
    Add-Content $lib "`r`npub mod market;`r`n" -Encoding UTF8
}

cargo fmt --all
if ($LASTEXITCODE -ne 0) { throw "Formatting failed" }

cargo test -p fortress-network
if ($LASTEXITCODE -ne 0) { throw "Network tests failed" }

cargo check --workspace
if ($LASTEXITCODE -ne 0) { throw "Workspace check failed" }

Write-Host "FORTRESS STEP 2 PASSED" -ForegroundColor Green
