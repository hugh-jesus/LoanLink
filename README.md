# LoanLink

An AMM pool providing liquidity for synthetic Bitcoin lending protocols, enabling collateralized debt positions on Stacks.

## Overview

LoanLink is a decentralized finance (DeFi) smart contract built on the Stacks blockchain using Clarity. It combines an Automated Market Maker (AMM) liquidity pool with a Collateralized Debt Position (CDP) system, allowing users to mint synthetic Bitcoin (synth-BTC) against STX collateral while providing liquidity and earning fees.

## Features

### AMM Liquidity Pool
- Constant product market maker (x * y = k) for STX/synth-BTC swaps
- Liquidity provider (LP) token system for tracking pool shares
- Protocol fee of 0.3% on all swaps
- Slippage protection with minimum output parameters

### Collateralized Debt Positions (CDPs)
- Mint synthetic BTC by depositing STX collateral
- Minimum collateralization ratio of 150%
- Liquidation threshold at 120%
- Flexible debt management (add collateral, repay debt)
- Liquidation mechanism for undercollateralized positions

### Token System
- LP tokens for liquidity providers
- Synthetic BTC (synth-btc) representing borrowed/minted Bitcoin

## Technical Specifications

| Parameter | Value |
|-----------|-------|
| Blockchain | Stacks |
| Language | Clarity |
| Version | 1.0.0 |
| Minimum Collateral Ratio | 150% (15000 basis points) |
| Liquidation Threshold | 120% (12000 basis points) |
| Protocol Fee | 0.3% (30 basis points) |
| Max CDPs per User | 10 |

### Error Codes

| Code | Description |
|------|-------------|
| u100 | ERR-NOT-AUTHORIZED |
| u101 | ERR-INSUFFICIENT-BALANCE |
| u102 | ERR-INVALID-AMOUNT |
| u103 | ERR-POOL-EMPTY |
| u104 | ERR-SLIPPAGE-TOO-HIGH |
| u105 | ERR-INSUFFICIENT-COLLATERAL |
| u106 | ERR-CDP-NOT-FOUND |
| u107 | ERR-CDP-HEALTHY |
| u108 | ERR-ZERO-LIQUIDITY |
| u109 | ERR-TRANSFER-FAILED |

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) - Clarity development environment
- [Node.js](https://nodejs.org/) - For running tests
- Stacks wallet for deployment

### Setup

1. Clone the repository:
```bash
git clone https://github.com/your-username/LoanLink.git
cd LoanLink
```

2. Install dependencies:
```bash
cd LoanLink_contract
npm install
```

3. Verify the installation:
```bash
clarinet check
```

## Usage Examples

### Initialize the Pool (Contract Owner Only)

```clarity
;; Initialize pool with 1,000,000 STX and 20 synth-BTC
(contract-call? .LoanLink initialize-pool u1000000000000 u20000000)
```

### Add Liquidity

```clarity
;; Add 10,000 STX worth of liquidity
(contract-call? .LoanLink add-liquidity u10000000000)
```

### Remove Liquidity

```clarity
;; Remove liquidity by burning 1000 LP tokens
(contract-call? .LoanLink remove-liquidity u1000)
```

### Swap STX for Synthetic BTC

```clarity
;; Swap 1000 STX for synth-BTC, expecting at least 0.019 synth-BTC
(contract-call? .LoanLink swap-stx-for-synth u1000000000 u19000)
```

### Swap Synthetic BTC for STX

```clarity
;; Swap 0.01 synth-BTC for STX, expecting at least 400 STX
(contract-call? .LoanLink swap-synth-for-stx u10000 u400000000)
```

### Open a CDP

```clarity
;; Open CDP with 75,000 STX collateral, borrowing 1 synth-BTC
(contract-call? .LoanLink open-cdp u75000000000 u1000000)
```

### Manage CDP

```clarity
;; Add 10,000 STX collateral to CDP #1
(contract-call? .LoanLink add-collateral u1 u10000000000)

;; Repay 0.5 synth-BTC of debt on CDP #1
(contract-call? .LoanLink repay-debt u1 u500000)

;; Close CDP #1 (requires full debt repayment)
(contract-call? .LoanLink close-cdp u1)
```

### Liquidate Undercollateralized CDP

```clarity
;; Liquidate CDP #5 if below 120% collateralization
(contract-call? .LoanLink liquidate-cdp u5)
```

### Query Functions

```clarity
;; Get pool information
(contract-call? .LoanLink get-pool-info)

;; Get user's LP token balance
(contract-call? .LoanLink get-lp-balance 'SP123...)

;; Get CDP details
(contract-call? .LoanLink get-cdp u1)

;; Get user's CDPs
(contract-call? .LoanLink get-user-cdps 'SP123...)

;; Check CDP health status
(contract-call? .LoanLink get-cdp-health u1)

;; Get swap quote (STX to synth-BTC)
(contract-call? .LoanLink get-stx-to-synth-quote u1000000000)

;; Get swap quote (synth-BTC to STX)
(contract-call? .LoanLink get-synth-to-stx-quote u10000)

;; Calculate required collateral for debt amount
(contract-call? .LoanLink calculate-required-collateral u1000000)
```

## Contract Functions Documentation

### Public Functions

#### Pool Management

| Function | Parameters | Description |
|----------|------------|-------------|
| `initialize-pool` | `stx-amount`, `synth-amount` | Initialize the AMM pool (owner only) |
| `add-liquidity` | `stx-amount` | Add liquidity and receive LP tokens |
| `remove-liquidity` | `lp-amount` | Burn LP tokens and withdraw liquidity |

#### Swapping

| Function | Parameters | Description |
|----------|------------|-------------|
| `swap-stx-for-synth` | `stx-amount`, `min-synth-out` | Swap STX for synthetic BTC |
| `swap-synth-for-stx` | `synth-amount`, `min-stx-out` | Swap synthetic BTC for STX |

#### CDP Operations

| Function | Parameters | Description |
|----------|------------|-------------|
| `open-cdp` | `collateral-amount`, `debt-amount` | Create a new CDP |
| `close-cdp` | `cdp-id` | Close CDP and retrieve collateral |
| `add-collateral` | `cdp-id`, `amount` | Add collateral to existing CDP |
| `repay-debt` | `cdp-id`, `amount` | Repay portion of CDP debt |
| `liquidate-cdp` | `cdp-id` | Liquidate undercollateralized CDP |

#### Admin Functions

| Function | Parameters | Description |
|----------|------------|-------------|
| `update-btc-price` | `new-price` | Update BTC price oracle (owner only) |
| `withdraw-fees` | none | Withdraw accumulated protocol fees (owner only) |

### Read-Only Functions

| Function | Parameters | Returns |
|----------|------------|---------|
| `get-pool-info` | none | Pool state including balances, LP supply, prices |
| `get-lp-balance` | `user` | User's LP token balance |
| `get-cdp` | `cdp-id` | CDP details (owner, collateral, debt, timestamp) |
| `get-user-cdps` | `user` | List of user's CDP IDs |
| `get-cdp-health` | `cdp-id` | Collateral ratio and liquidation status |
| `get-stx-to-synth-quote` | `stx-amount` | Expected synth-BTC output |
| `get-synth-to-stx-quote` | `synth-amount` | Expected STX output |
| `calculate-required-collateral` | `debt-amount` | Minimum collateral for desired debt |

## Deployment Guide

### Local Development

1. Start the Clarinet console:
```bash
cd LoanLink_contract
clarinet console
```

2. Deploy and test contracts interactively in the REPL.

### Testnet Deployment

1. Configure your deployment settings in `settings/Devnet.toml` or `settings/Testnet.toml`.

2. Generate deployment plan:
```bash
clarinet deployments generate --testnet
```

3. Apply the deployment:
```bash
clarinet deployments apply --testnet
```

### Mainnet Deployment

1. Ensure thorough testing on testnet.

2. Update `settings/Mainnet.toml` with production configuration.

3. Generate and review deployment plan:
```bash
clarinet deployments generate --mainnet
```

4. Deploy to mainnet:
```bash
clarinet deployments apply --mainnet
```

### Post-Deployment

1. Initialize the pool with desired liquidity amounts
2. Set the initial BTC price using `update-btc-price`
3. Verify all read-only functions return expected values

## Testing

Run the test suite:

```bash
cd LoanLink_contract
npm test
```

Or with Vitest directly:

```bash
npx vitest
```

## Security Notes

### Important Considerations

1. **Oracle Dependency**: The `update-btc-price` function simulates an oracle. In production, integrate with a reliable price oracle (e.g., Redstone, DIA) to prevent price manipulation.

2. **Owner Privileges**: The contract owner has significant control:
   - Can initialize the pool
   - Can update BTC prices
   - Can withdraw protocol fees

   Consider implementing a multi-sig or DAO governance for production.

3. **Liquidation Risks**:
   - CDPs below 120% collateralization ratio can be liquidated
   - Users should monitor their positions during high volatility
   - Liquidators receive full collateral for covering the debt

4. **Slippage Protection**: Always use appropriate `min-out` parameters when swapping to protect against front-running and price manipulation.

5. **LP Token Risks**: Liquidity providers are exposed to impermanent loss when the price ratio changes significantly.

6. **Integer Math**: All calculations use integer arithmetic with basis points (10000) for precision. Be aware of potential rounding in large calculations.

7. **Reentrancy**: Clarity's design prevents reentrancy attacks by nature of the language.

8. **Maximum CDPs**: Users are limited to 10 CDPs to prevent state bloat.

### Audit Recommendations

Before mainnet deployment:
- Conduct a professional security audit
- Perform extensive testnet testing
- Implement monitoring for unusual activity
- Consider a bug bounty program

## Architecture

```
LoanLink_contract/
├── contracts/
│   └── LoanLink.clar      # Main contract
├── tests/                  # Test files
├── settings/              # Network configurations
├── Clarinet.toml          # Clarinet configuration
├── package.json           # Node.js dependencies
├── tsconfig.json          # TypeScript configuration
└── vitest.config.js       # Test runner configuration
```

## License

This project is open source. See the LICENSE file for details.

## Contributing

Contributions are welcome! Please:
1. Fork the repository
2. Create a feature branch
3. Submit a pull request with clear description of changes

## Support

For questions and support:
- Open an issue on GitHub
- Join our Discord community
- Check the Stacks documentation at https://docs.stacks.co
