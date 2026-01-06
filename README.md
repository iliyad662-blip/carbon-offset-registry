
A blockchain-based accountability application for tracking personal carbon emissions and offsetting them through verifiable carbon credits on the Stacks blockchain.

## Overview

This smart contract system allows individuals to register their carbon footprints, purchase verified carbon credits, and retire them to offset their environmental impact. The platform provides full transparency through on-chain tracking of all emissions data and offset transactions.

## Core Features

### Emissions Tracking
- Register personal carbon footprint measurements
- Track emissions over time with timestamps
- Support for multiple emission categories (transportation, energy, consumption)
- Historical emissions data stored immutably on-chain

### Carbon Credit Management
- Purchase verified carbon credits from approved providers
- Credits represented as fungible tokens with unique batch identifiers
- Transparent pricing and availability tracking
- Provider verification system to ensure credit legitimacy

### Offset Retirement
- Retire carbon credits permanently to offset emissions
- Link retired credits to specific emission records
- Generate verifiable proof of offset actions
- Public accountability through transparent retirement records

### Accountability & Transparency
- Public ledger of all user emissions and offsets
- Calculate net carbon balance (emissions minus offsets)
- View historical offset activity
- Verification mechanisms to prevent double-counting

## Technical Implementation

Built entirely in Clarity smart contract language for the Stacks blockchain. The contract uses:

- **Maps** for storing user emissions, credit balances, and retirement records
- **Data Variables** for tracking global statistics and provider registry
- **Public Functions** for user interactions and administrative actions
- **Read-Only Functions** for querying data and calculating balances

## Getting Started

### Prerequisites
- Clarinet CLI installed
- Node.js for running tests

### Installation

```bash
cd carbon-offset-registry
npm install
```

### Testing

```bash
clarinet check
npm test
```

## Contract Architecture

The system tracks three primary entities:

1. **Users** - Individuals registering emissions and purchasing offsets
2. **Carbon Credits** - Verifiable offset units from approved providers
3. **Retirement Records** - Permanent proof of offset actions

All data is stored on-chain with cryptographic verification ensuring data integrity and preventing tampering.

## Usage Examples

### Register Emissions
Users submit their calculated carbon footprint for a specific time period, categorized by source (e.g., travel, home energy).

### Purchase Credits
Users buy carbon credits from verified providers at market rates. Credits are transferred to their account balance.

### Retire Credits for Offset
Users permanently retire credits equal to or exceeding their emissions, creating an immutable offset record.

### Check Balance
Anyone can verify a user's net carbon position by querying their total emissions versus retired offsets.

## Security Considerations

- Only verified providers can issue carbon credits
- Credits cannot be retired twice (prevention of double-counting)
- All emission records are immutable once submitted
- Administrative functions restricted to contract deployer

## Future Enhancements

- Multi-signature approval for large credit issuances
- Time-weighted emission tracking
- Integration with external carbon registries
- Automated offset scheduling
- Carbon credit marketplace functionality

## License

MIT License - Open source for environmental impact
