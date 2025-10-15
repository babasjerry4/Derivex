# Derivex - Decentralized Derivatives Exchange

## Overview

Derivex is a transparent decentralized derivatives exchange built on Stacks blockchain using Clarity smart contracts. It enables users to trade futures and options contracts in a fully decentralized, transparent, and secure environment.

## Key Features

### 🔮 Futures Trading
- Create and trade futures contracts with custom expiration dates
- Automated settlement at expiration
- Collateral-backed positions for risk management
- Support for both long and short positions

### 📈 Options Trading
- Call and put options with customizable strike prices and expiration dates
- Premium-based trading system
- Automatic exercise at expiration if profitable
- European-style options (exercise only at expiration)

### 🔒 Risk Management
- Collateral requirements for position opening
- Liquidation mechanisms for under-collateralized positions
- Real-time position tracking and P&L calculation
- Margin call system for position management

### 💎 Transparency
- All trades and positions recorded on-chain
- Open-source smart contract code
- Transparent fee structure
- Auditable settlement processes

## Smart Contract Architecture

The Derivex system consists of two main smart contracts:

### 1. derivatives-core.clar
- **Primary Functions**: Contract creation, trading logic, settlement
- **Key Features**:
  - Futures contract management (create, trade, settle)
  - Options contract management (create, trade, exercise)
  - Price oracles and settlement logic
  - Fee collection and distribution

### 2. position-manager.clar
- **Primary Functions**: Position management, collateral handling, liquidations
- **Key Features**:
  - User position tracking
  - Collateral management and requirements
  - Liquidation engine
  - Profit and loss calculations

## Contract Specifications

### Data Types
- **Futures**: `{asset: principal, expiry: uint, strike-price: uint, size: uint, long: bool}`
- **Options**: `{asset: principal, expiry: uint, strike-price: uint, premium: uint, call: bool}`
- **Positions**: `{owner: principal, contract-id: uint, size: uint, collateral: uint}`

### Key Functions

#### Derivatives Core
- `create-futures-contract`: Create new futures contract
- `create-options-contract`: Create new options contract
- `trade-futures`: Execute futures trade
- `trade-options`: Execute options trade
- `settle-contract`: Settle expired contracts
- `exercise-option`: Exercise options contract

#### Position Manager
- `open-position`: Open new position with collateral
- `close-position`: Close existing position
- `add-collateral`: Add collateral to position
- `liquidate-position`: Liquidate under-collateralized position
- `get-position-pnl`: Calculate position profit/loss

## Usage Examples

### Creating a Futures Contract
```clarity
(contract-call? .derivatives-core create-futures-contract
  'SP1234...  ;; asset
  u1000000    ;; expiry block
  u50000      ;; strike price
  u100        ;; size
)
```

### Trading Options
```clarity
(contract-call? .derivatives-core trade-options
  u1          ;; contract-id
  u10         ;; quantity
  true        ;; is-call
)
```

### Opening a Position
```clarity
(contract-call? .position-manager open-position
  u1          ;; contract-id
  u50         ;; size
  u10000      ;; collateral-amount
)
```

## Risk Factors & Disclaimers

- **Smart Contract Risk**: Code has not been audited - use at your own risk
- **Market Risk**: Derivatives trading involves significant financial risk
- **Liquidation Risk**: Positions may be liquidated if collateral falls below requirements
- **Settlement Risk**: Automated settlement depends on accurate price oracles

## Development Setup

### Prerequisites
- [Clarinet](https://github.com/hirosystems/clarinet) installed
- Node.js and npm for testing
- Basic understanding of Clarity smart contracts

### Installation
```bash
git clone <repository-url>
cd Derivex
npm install
```

### Testing
```bash
clarinet check           # Syntax checking
clarinet test            # Run test suite
clarinet console         # Interactive testing
```

### Deployment
```bash
clarinet deploy          # Deploy to devnet
```

## Project Structure

```
Derivex/
├── contracts/
│   ├── derivatives-core.clar     # Main derivatives logic
│   └── position-manager.clar     # Position management
├── tests/
│   ├── derivatives-core_test.ts
│   └── position-manager_test.ts
├── settings/
│   ├── Devnet.toml
│   ├── Testnet.toml
│   └── Mainnet.toml
├── Clarinet.toml                 # Project configuration
├── package.json                  # Dependencies
└── README.md                     # This file
```

## Contributing

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Run tests: `clarinet test`
5. Submit a pull request

## License

This project is open source and available under the [MIT License](LICENSE).

---

**⚠️ IMPORTANT**: This is experimental software. Do not use with real funds without thorough testing and professional audit. The developers are not responsible for any financial losses.