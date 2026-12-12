$ErrorActionPreference = 'Stop'
$root = (Get-Location).Path
if (-not (Test-Path (Join-Path $root 'Cargo.toml'))) { throw 'Запусти скрипт из корня проекта FORTRESS, где лежит Cargo.toml.' }
$btcPath = Join-Path $root 'crates\fortress-bitcoin\src\esplora.rs'
$netPath = Join-Path $root 'crates\fortress-network\src\lib.rs'
$mainPath = Join-Path $root 'apps\desktop-test\src\main.rs'
foreach ($p in @($btcPath,$netPath,$mainPath)) { if (-not (Test-Path $p)) { throw "Не найден файл проекта: $p. Убедись, что ONE-STEP уже установлен." } }
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$backupRoot = Join-Path $root "backups\testnet-build-$stamp"
New-Item -ItemType Directory -Force -Path $backupRoot | Out-Null
foreach ($p in @($btcPath,$netPath,$mainPath)) {
  $rel = $p.Substring($root.Length).TrimStart('\')
  $dest = Join-Path $backupRoot $rel
  New-Item -ItemType Directory -Force -Path (Split-Path $dest -Parent) | Out-Null
  Copy-Item $p $dest -Force
}
function Read-Utf8([string]$p) { [System.IO.File]::ReadAllText($p, [System.Text.Encoding]::UTF8) }
function Write-Utf8([string]$p,[string]$s) { [System.IO.File]::WriteAllText($p,$s,[System.Text.UTF8Encoding]::new($false)) }

# Bitcoin Signet support; normalize line endings to make patching reliable on Windows PowerShell.
$nl = "`r`n"
$btc = (Read-Utf8 $btcPath) -replace "`r`n", "`n"
if ($btc -notmatch 'Signet') {
  $btc = [regex]::Replace($btc, '(?m)^    Testnet,\n}', "    Testnet,`n    Signet,`n}", 1)
  $btc = $btc.Replace('            Self::Testnet => Network::Testnet,', "            Self::Testnet => Network::Testnet,`n            Self::Signet => Network::Signet,")
  $btc = $btc.Replace('            Self::Testnet => "https://mempool.space/testnet/api",', "            Self::Testnet => `"https://mempool.space/testnet/api`",`n            Self::Signet => `"https://mempool.space/signet/api`",")
  $btc = $btc.Replace('        assert_eq!(BitcoinNetwork::Testnet.bitcoin_network(), Network::Testnet);', "        assert_eq!(BitcoinNetwork::Testnet.bitcoin_network(), Network::Testnet);`n        assert_eq!(BitcoinNetwork::Signet.bitcoin_network(), Network::Signet);")
  if ($btc -notmatch '(?m)^    Signet,$' -or $btc -notmatch 'Self::Signet => Network::Signet' -or $btc -notmatch 'https://mempool\.space/signet/api') {
    throw 'Не удалось добавить Signet в Bitcoin RPC-модуль. Смотри резервную копию.'
  }
  Write-Utf8 $btcPath ($btc -replace "`n", $nl)
}

# Register Bitcoin Signet; Sepolia and other existing testnets remain available.
$net = (Read-Utf8 $netPath) -replace "`r`n", "`n"
if ($net -notmatch 'Bitcoin Signet') {
  $net = [regex]::Replace($net, 'pub enum Network \{\n    Mainnet,\n    Testnet,\n\}', "pub enum Network {`n    Mainnet,`n    Testnet,`n    Signet,`n}", 1)
  $profilePattern = '(?s)(    NetworkProfile \{\n        chain: Chain::Bitcoin,\n        network: Network::Testnet,\n        name: "Bitcoin Testnet",\n        chain_id: None,\n        rpc_env: "FORTRESS_BTC_TESTNET_RPC",\n        explorer: "https://mempool\.space/testnet",\n    \},)'
$signetProfile = @'
    NetworkProfile {
        chain: Chain::Bitcoin,
        network: Network::Signet,
        name: "Bitcoin Signet",
        chain_id: None,
        rpc_env: "FORTRESS_BTC_SIGNET_RPC",
        explorer: "https://mempool.space/signet",
    },
'@
  $signetProfile = $signetProfile.TrimEnd()
  $net = [regex]::Replace($net, $profilePattern, ('$1' + "`n" + $signetProfile), 1)
  $net = [regex]::Replace($net, 'fn all_ten_profiles_exist\(\) \{\n\s*assert_eq!\(PROFILES\.len\(\), 10\);', "fn all_profiles_exist() {`n        assert_eq!(PROFILES.len(), 11);", 1)
  $chainTestPattern = @'
fn all_chains_have_both_modes\(\) \{[\s\S]*?
    \}
'@
  $chainTestReplacement = @'
fn all_testnet_profiles_exist() {
        for chain in [Chain::Ethereum, Chain::Ton, Chain::Solana, Chain::Tron] {
            assert!(profile(chain, Network::Testnet).is_ok());
        }
        assert!(profile(Chain::Bitcoin, Network::Signet).is_ok());
        assert!(profile(Chain::Bitcoin, Network::Testnet).is_ok());
    }
'@
  $signetProfile = $signetProfile.TrimEnd()
  $net = [regex]::Replace($net, $chainTestPattern, $chainTestReplacement, 1)
  if ($net -notmatch 'Bitcoin Signet' -or $net -notmatch 'Network::Signet') { throw 'Не удалось добавить профиль Signet. Смотри резервную копию.' }
  Write-Utf8 $netPath ($net -replace "`n", $nl)
}

# Label this executable honestly as a testnet diagnostic build.
$main = @'
fn main() {
    println!("============================================");
    println!("          FORTRESS TESTNET BUILD");
    println!("============================================");
    println!("Version: 0.1.0-testnet");
    println!("Build: Windows x64 console diagnostic");
    println!("Network policy: TEST NETWORKS ONLY");
    println!();
    println!("Enabled test-network targets:");
    println!("  Bitcoin : Signet");
    println!("  Ethereum: Sepolia (chain ID 11155111)");
    println!("  TON     : Testnet");
    println!("  Solana  : Devnet");
    println!("  TRON    : Nile Testnet");
    println!();
    println!("Modules:");
    println!("  Core         {}", fortress_core::module_name());
    println!("  Crypto       {}", fortress_crypto::module_name());
    println!("  Keys         {}", fortress_keys::version());
    println!("  Storage      {}", fortress_storage::module_name());
    println!("  Transactions {}", fortress_transactions::module_name());
    println!("  Network      {}", fortress_network::module_name());
    println!("  Bitcoin      {}", fortress_bitcoin::module_name());
    println!("  Ethereum     {}", fortress_ethereum::module_name());
    println!("  TON          {}", fortress_ton::module_name());
    println!("  Solana       {}", fortress_solana::module_name());
    println!("  TRON         {}", fortress_tron::module_name());
    println!();
    println!("NOTE: This is a diagnostic console executable, not a GUI wallet.");
    println!("No private keys are imported and no transactions are signed or sent.");
    println!("Use test networks only. Mainnet transaction operations are not enabled.");
}
'@
Write-Utf8 $mainPath $main

Write-Host '1/5 Formatting workspace...' -ForegroundColor Cyan
cargo fmt --all
if ($LASTEXITCODE -ne 0) { throw 'cargo fmt failed' }
Write-Host '2/5 Running all workspace tests...' -ForegroundColor Cyan
cargo test --workspace
if ($LASTEXITCODE -ne 0) { throw 'cargo test --workspace failed. No executable was published.' }
Write-Host '3/5 Checking workspace...' -ForegroundColor Cyan
cargo check --workspace
if ($LASTEXITCODE -ne 0) { throw 'cargo check --workspace failed. No executable was published.' }
Write-Host '4/5 Building optimized Windows executable...' -ForegroundColor Cyan
cargo build --release -p fortress-desktop-test
if ($LASTEXITCODE -ne 0) { throw 'Release build failed.' }
$exe = Join-Path $root 'target\release\fortress-desktop-test.exe'
if (-not (Test-Path $exe)) { throw "Cargo did not produce expected executable: $exe" }
$dist = Join-Path $root 'dist'
New-Item -ItemType Directory -Force -Path $dist | Out-Null
$outExe = Join-Path $dist 'FORTRESS-Testnet.exe'
Copy-Item $exe $outExe -Force
Write-Host '5/5 Running executable smoke test...' -ForegroundColor Cyan
& $outExe
if ($LASTEXITCODE -ne 0) { throw 'Executable smoke test failed.' }
Write-Host ''
Write-Host 'FORTRESS TESTNET BUILD PASSED' -ForegroundColor Green
Write-Host "EXE: $outExe"
Write-Host "Backups: $backupRoot"
