# Marklease - Smart Street Market Lease System 🏪

A blockchain-based temporary rental contract system for market stalls built on Stacks that enables transparent, automated leasing of street market spaces.

## Overview

Marklease is a decentralized application that streamlines the process of renting market stalls through smart contracts. Market operators can list available stalls, vendors can lease them for specific periods, and all transactions are handled transparently on the blockchain with automated deposit handling and dispute resolution.

## Features

### Core Functionality
- **Stall Management**: Market operators can register and manage market stall inventory
- **Temporary Leasing**: Vendors can lease stalls for flexible time periods (daily, weekly, monthly)
- **Automated Deposits**: Smart contract handles security deposits and rental payments
- **Lease Enforcement**: Blockchain-based enforcement of lease terms and conditions
- **Dispute Resolution**: Built-in mechanism for handling lease disputes
- **Revenue Tracking**: Comprehensive tracking of rental income and stall performance

### Smart Contracts
- **stall-manager.clar**: Handles stall registration, availability, and operator management
- **lease-tracker.clar**: Manages lease agreements, payments, deposits, and dispute resolution

## How It Works

1. **Stall Registration**: Market operators register available stalls with location and pricing
2. **Lease Request**: Vendors browse available stalls and submit lease applications
3. **Payment Processing**: Security deposits and rental payments are held in escrow
4. **Lease Activation**: Smart contract activates lease and transfers stall access rights
5. **Monitoring**: System monitors lease compliance and handles violations
6. **Settlement**: At lease end, deposits are returned or penalties applied based on conditions

## Technical Architecture

### Smart Contracts Structure
```
marklease/
├── contracts/
│   ├── stall-manager.clar       # Stall inventory and operator management
│   └── lease-tracker.clar       # Lease agreements and payment processing
├── tests/                       # Contract tests
├── settings/                    # Network configurations
└── package.json                 # Dependencies and scripts
```

### Key Data Structures
- **Stalls**: Location, size, daily rate, availability status, operator address
- **Leases**: Vendor, stall ID, start/end dates, payment amounts, deposit status
- **Operators**: Market operator profiles with stall management permissions
- **Payments**: Escrow handling for deposits, rent, and penalty payments

## Getting Started

### Prerequisites
- Clarinet CLI installed
- Node.js and npm
- Stacks wallet for testing

### Installation
```bash
# Clone the repository
git clone <repository-url>
cd marklease

# Install dependencies
npm install

# Check contracts
clarinet check

# Run tests
npm test
```

### Development
```bash
# Create new contract
clarinet contract new <contract-name>

# Check syntax
clarinet check

# Run local testnet
clarinet integrate
```

## Contract APIs

### Stall Manager Contract Functions

#### Operator Management
- `register-operator()`: Register as a market operator
- `get-operator(address)`: Retrieve operator information
- `update-operator-status(address, active)`: Enable/disable operator

#### Stall Management  
- `register-stall(location, size, daily-rate)`: Add new stall to market
- `update-stall-rate(stall-id, new-rate)`: Modify stall pricing
- `toggle-stall-availability(stall-id)`: Enable/disable stall for leasing
- `get-stall(stall-id)`: Retrieve stall details and status

### Lease Tracker Contract Functions

#### Lease Management
- `create-lease(stall-id, start-date, duration-days)`: Submit lease application
- `approve-lease(lease-id)`: Operator approves lease request
- `cancel-lease(lease-id)`: Cancel active lease with penalties
- `get-lease(lease-id)`: Retrieve lease details and status

#### Payment Processing
- `pay-deposit(lease-id, amount)`: Submit security deposit for lease
- `pay-rent(lease-id, amount)`: Pay rental fees for active lease
- `claim-refund(lease-id)`: Claim deposit refund after lease completion
- `process-penalty(lease-id, penalty-amount)`: Handle lease violation penalties

## Lease Mechanism

### Payment Structure
- **Security Deposit**: Typically 1-2x daily rate to cover damages
- **Rental Payment**: Daily/weekly/monthly rates based on stall and duration
- **Processing Fees**: Small percentage for platform operations
- **Penalty System**: Automated penalties for lease violations

### Lease States
1. **Pending**: Lease application submitted, awaiting approval
2. **Active**: Lease approved and vendor has stall access
3. **Completed**: Lease ended successfully with deposit return
4. **Violated**: Lease breach detected with penalty processing
5. **Disputed**: Formal dispute raised requiring resolution

### Security Features
- **Escrow Protection**: All payments held securely until conditions met
- **Automated Enforcement**: Smart contracts enforce lease terms automatically
- **Dispute Resolution**: Multi-party arbitration system for conflicts
- **Operator Verification**: Only verified operators can manage stalls

## Testing

Run the test suite to validate contract functionality:

```bash
npm test
```

Tests cover:
- Stall registration and management
- Lease creation and approval process
- Payment handling and escrow functions
- Dispute resolution workflows
- Edge cases and error handling

## Deployment

### Testnet Deployment
```bash
clarinet deploy --testnet
```

### Mainnet Deployment
```bash
clarinet deploy --mainnet
```

## Contributing

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Add tests for new functionality
5. Run `clarinet check` to validate syntax
6. Submit a pull request

## Security Considerations

- All payments are held in secure escrow until conditions are met
- Stall ownership is cryptographically verified
- Lease terms are immutably recorded on blockchain
- Multi-signature requirements for high-value transactions
- Regular security audits and vulnerability assessments

## Business Model

### Revenue Sources
- **Platform Fees**: Small percentage on each successful lease
- **Premium Features**: Advanced analytics and stall management tools
- **Dispute Resolution**: Fees for formal arbitration services
- **Integration Services**: API access for market management platforms

## Roadmap

- [ ] Mobile app for vendors and operators
- [ ] Integration with IoT sensors for stall monitoring
- [ ] Multi-market support across different cities
- [ ] Advanced analytics dashboard
- [ ] Integration with payment processors
- [ ] Reputation scoring for vendors and operators

## License

This project is licensed under the MIT License - see the LICENSE file for details.

## Support

For questions and support:
- Create an issue on GitHub
- Join our community Discord
- Check the documentation wiki

---

**Marklease** - Revolutionizing street market leasing through blockchain technology! 🌟
