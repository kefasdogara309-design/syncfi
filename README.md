
SyncFi is a decentralized platform for managing audiovisual synchronization rights on the blockchain. The system facilitates transparent licensing between music rights holders and media producers who need to synchronize audio tracks with visual content (films, TV shows, commercials, video games, and streaming content).

## Core Functionality

### Rights Management
- Register musical compositions with metadata and ownership details
- Define licensing terms including duration, territory, and usage scope
- Track exclusive vs non-exclusive licensing arrangements
- Immutable record of ownership and licensing history

### Licensing Operations
- Submit licensing requests with project specifications
- Automated approval workflow based on predefined criteria
- Escrow-based payment system for secure transactions
- Revenue distribution for co-ownership scenarios

### Royalty Distribution
- Automatic split payments to multiple rights holders
- Transparent transaction history on-chain
- Configurable royalty percentages per rights holder
- Support for both upfront fees and recurring royalties

## Technical Architecture

The SyncFi smart contract implements a comprehensive rights management system with the following components:

- **Composition Registry**: Stores metadata, ownership, and licensing terms
- **Licensing Engine**: Handles request submission, approval, and payment processing
- **Access Control**: Role-based permissions for rights holders and administrators
- **Financial Settlement**: Automated payment distribution with escrow mechanics

## Contract Features

- Composition registration with detailed metadata
- Flexible licensing terms (exclusive/non-exclusive, territory, duration)
- Multi-party ownership support with revenue splitting
- License request and approval workflow
- Escrow-based payment protection
- License renewal and termination capabilities
- Comprehensive query interface for transparency

## Usage Scenarios

1. **Music Publisher**: Register catalog of compositions with licensing terms
2. **Film Producer**: Request sync license for specific composition in movie
3. **Commercial Agency**: License track for advertising campaign with territorial restrictions
4. **Game Studio**: Secure non-exclusive license for background music
5. **Streaming Platform**: Manage licenses across multiple content types

## Getting Started

### Prerequisites
- Clarinet CLI installed
- Basic understanding of Clarity smart contracts
- Familiarity with blockchain-based licensing concepts

### Installation

```bash
cd syncfi
clarinet check
```

### Running Tests

```bash
clarinet test
```

## License Structure

Each license includes:
- Composition identifier
- Licensee principal
- License type (exclusive/non-exclusive)
- Usage scope (film, tv, commercial, game, streaming)
- Territory restrictions
- Duration (start and end blocks)
- Financial terms (upfront fee, royalty percentage)
- Approval status and payment confirmation

## Security Considerations

- Only registered rights holders can modify composition details
- Escrow system prevents payment disputes
- License validity checks prevent unauthorized usage
- Immutable audit trail for all transactions
- Territory and duration enforcement at contract level

## Future Enhancements

- Integration with off-chain metadata storage (IPFS)
- Advanced royalty calculation with usage metrics
- Dispute resolution mechanism
- Automated license renewal reminders
- Analytics dashboard for rights holders

## Contributing

This is a demonstration smart contract for educational and development purposes. Contributions and feedback are welcome.

## Support

For questions or issues, please refer to the documentation in the `/docs` directory.
