# basis-point-splitter

Basis point fee splitter is a single self-contained Solidity contract. It receives ETH, distributes it by fixed basis-point shares, and exposes view helpers for integrators and deployment checks.

## Quick start

```sh
solc --bin --abi src/BasisPointFeeSplitter.sol -o build
python3 tools/compile_abi.py --source src/BasisPointFeeSplitter.sol --out build
```

The helper wraps solc and writes `build/BasisPointFeeSplitter.abi.json` plus `build/BasisPointFeeSplitter.bin`. It expects `solc` on PATH or `--solc` to point at a compiler binary.

## Helper flags

| Flag | Default | Purpose |
| --- | --- | --- |
| `--source` | `src/BasisPointFeeSplitter.sol` | Solidity input file |
| `--out` | `build` | Directory for ABI and bytecode |
| `--solc` | `solc` | Compiler executable |
| `--quiet` | off | Suppress per-file status output |
| `--check` | off | Compile only and discard artifacts |

Exit codes: `0` success, `1` compile or IO failure, `2` invalid arguments.

## Contract API

| Function | Kind | Notes |
| --- | --- | --- |
| `split()` | payable | Splits `msg.value` across current shares |
| `shares()` | view | Returns recipients, bps values, and total |
| `previewSplit(amount)` | view | Returns exact transfer amounts and dust |
| `replaceRecipients(accounts, bps)` | owner | Replaces the full table; total must be 10,000 |
| `setShare(account, bps)` | owner | Updates one share while preserving the total |
| `pause()` / `unpause()` | owner | Blocks and restores value splitting |

Sample helper output:

```text
compiled src/BasisPointFeeSplitter.sol
wrote build/BasisPointFeeSplitter.abi.json
wrote build/BasisPointFeeSplitter.bin
```

## Tests

There is no JavaScript test runner in this repository. Compile the contract and inspect the ABI for the expected selectors:

```sh
solc --bin --abi src/BasisPointFeeSplitter.sol
```

Rounding dust stays in the contract and can be swept by the owner with `sweepDust(address)`. Deployment notes and gas observations live under `docs/`.
