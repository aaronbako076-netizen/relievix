# Relievix - Tokenized Relief Vouchers System

Relievix is a blockchain-based relief distribution system that enables transparent, efficient, and secure distribution of emergency relief vouchers for essential supplies like food and water.

## Overview

The Relievix system consists of smart contracts that manage:
- Relief voucher issuance and distribution
- Voucher redemption for essential supplies
- Supply inventory management
- Administrative controls for relief operations

## Key Features

- **Transparent Distribution**: All voucher issuance and redemption activities are recorded on-chain
- **Secure Access Control**: Only authorized relief administrators can issue vouchers
- **Supply Management**: Track available relief supplies and their quantities
- **User-Friendly**: Simple voucher redemption process for beneficiaries
- **Audit Trail**: Complete history of all relief distribution activities

## Smart Contracts

### Relief Voucher Contract (`relief-voucher.clar`)
- Manages voucher issuance to beneficiaries
- Tracks voucher balances and redemption
- Implements access controls for administrators

### Supply Management Contract (`supply-management.clar`)
- Manages inventory of relief supplies
- Handles supply replenishment
- Tracks supply distribution

## System Workflow

1. **Setup**: Relief administrators are registered in the system
2. **Supply Addition**: Available supplies (food, water) are added to inventory
3. **Voucher Issuance**: Vouchers are issued to beneficiaries based on need assessment
4. **Redemption**: Beneficiaries redeem vouchers for specific supplies
5. **Tracking**: All activities are logged for transparency and auditing

## Getting Started

### Prerequisites
- Clarinet CLI installed
- Node.js and npm for testing
- Basic understanding of Clarity smart contracts

### Installation

```bash
# Clone the repository
git clone [repository-url]
cd relievix

# Install dependencies
npm install

# Check contract syntax
clarinet check

# Run tests
npm test
```

### Testing

The project includes comprehensive tests to ensure contract functionality:

```bash
# Run all tests
npm test

# Check contract syntax
clarinet check
```

## Usage

### For Relief Administrators

1. **Register as Administrator**: System administrators can add new relief administrators
2. **Add Supplies**: Register available food and water supplies with quantities
3. **Issue Vouchers**: Distribute vouchers to verified beneficiaries

### For Beneficiaries

1. **Receive Vouchers**: Vouchers are issued by relief administrators
2. **Check Balance**: View available voucher balance
3. **Redeem Supplies**: Exchange vouchers for food or water supplies

## Technical Architecture

The system uses Clarity smart contracts deployed on the Stacks blockchain, providing:
- Immutable transaction records
- Cryptographic security
- Decentralized operation
- Transparent governance

## Security Considerations

- Multi-signature administrative controls
- Input validation and error handling
- Rate limiting for voucher issuance
- Supply verification mechanisms

## Contributing

1. Fork the repository
2. Create a feature branch
3. Implement changes with tests
4. Submit a pull request

## License

This project is developed for humanitarian relief purposes and is open for community contributions.

## Contact

For questions or support regarding the Relievix system, please open an issue in the repository.
