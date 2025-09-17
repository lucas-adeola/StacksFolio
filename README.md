# StacksFolio - Intelligent Crypto Portfolio Rebalancing Protocol

[![Stacks](https://img.shields.io/badge/Built%20on-Stacks-5546FF?style=flat-square)](https://stacks.co)
[![Clarity](https://img.shields.io/badge/Language-Clarity-00D4AM?style=flat-square)](https://clarity-lang.org)

## Overview

StacksFolio is a comprehensive decentralized portfolio management system that enables users to create, manage, and automatically rebalance diversified cryptocurrency portfolios with precise allocation controls and built-in risk management. Built on Stacks Layer 2, the protocol provides institutional-grade tools for retail investors while maintaining complete user custody and control.

## Key Features

- **Multi-Asset Portfolio Creation**: Support for 2-10 tokens per portfolio with customizable allocation
- **Precise Allocation System**: Percentage-based allocation using basis points (0.01% precision)
- **Automated Rebalancing**: Configurable thresholds with algorithmic rebalancing mechanisms
- **Gas-Efficient Operations**: Optimized for Stacks Layer 2 with reduced transaction costs
- **Non-Custodial Architecture**: Users maintain complete control over their assets
- **Transparent Protocol Fees**: Clear fee structure with comprehensive audit trails

## Architecture

### System Overview

```
┌─────────────────┐    ┌─────────────────┐    ┌─────────────────┐
│   User Interface│    │  StacksFolio    │    │   Token Assets  │
│                 │    │   Protocol      │    │                 │
│ • Portfolio Mgmt│◄──►│                 │◄──►│ • SIP-010 Tokens│
│ • Rebalancing   │    │ • Portfolio     │    │ • Multi-Chain   │
│ • Analytics     │    │   Creation      │    │   Support       │
└─────────────────┘    │ • Rebalancing   │    └─────────────────┘
                       │ • Fee Management│    
                       └─────────────────┘    
                               │
                       ┌─────────────────┐
                       │  Stacks Layer 2 │
                       │                 │
                       │ • Smart Contract│
                       │ • State Storage │
                       │ • Transaction   │
                       │   Processing    │
                       └─────────────────┘
```

### Contract Architecture

The StacksFolio protocol consists of three primary data structures and a comprehensive function library:

#### Core Data Maps

1. **Portfolios Map**
   - Stores portfolio metadata including owner, timestamps, and status
   - Key: `portfolio-id (uint)`
   - Value: Portfolio configuration and state

2. **PortfolioAssets Map**
   - Manages individual token allocations within portfolios
   - Key: `{portfolio-id, token-id}`
   - Value: Target percentages, current amounts, token addresses

3. **UserPortfolios Map**
   - Tracks portfolio ownership for efficient user queries
   - Key: `principal (user address)`
   - Value: List of owned portfolio IDs (max 20)

#### Function Categories

- **Read-Only Functions**: Portfolio queries and rebalancing calculations
- **Portfolio Management**: Creation, updates, and rebalancing operations
- **Private Helpers**: Validation, initialization, and utility functions
- **Protocol Administration**: Ownership and configuration management

## Data Flow

### Portfolio Creation Flow

```mermaid
graph TD
    A[User Initiates Portfolio Creation] --> B[Validate Input Parameters]
    B --> C{Valid Tokens & Percentages?}
    C -->|No| D[Return Error]
    C -->|Yes| E[Generate Portfolio ID]
    E --> F[Create Portfolio Metadata]
    F --> G[Initialize Asset Allocations]
    G --> H[Update User Portfolio Registry]
    H --> I[Return Portfolio ID]
```

### Rebalancing Flow

```mermaid
graph TD
    A[User Requests Rebalancing] --> B[Verify Portfolio Ownership]
    B --> C{Authorized?}
    C -->|No| D[Return ERR-NOT-AUTHORIZED]
    C -->|Yes| E[Check Portfolio Status]
    E --> F{Portfolio Active?}
    F -->|No| G[Return ERR-INVALID-PORTFOLIO]
    F -->|Yes| H[Calculate Target Allocations]
    H --> I[Execute Rebalancing Logic]
    I --> J[Update Last Rebalanced Timestamp]
    J --> K[Return Success]
```

## Installation & Deployment

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) for local development
- [Stacks CLI](https://docs.stacks.co/write-smart-contracts/cli-wallet-quickstart) for deployment
- Node.js 16+ for frontend integration

### Local Development

```bash
# Clone the repository
git clone https://github.com/your-org/stacksfolio
cd stacksfolio

# Install Clarinet
curl -L https://github.com/hirosystems/clarinet/releases/latest/download/clarinet-linux-x64.tar.gz | tar xz
sudo mv clarinet /usr/local/bin

# Initialize project
clarinet new stacksfolio
cd stacksfolio

# Add the contract
cp ../stacksfolio.clar contracts/

# Run tests
clarinet test

# Check contract
clarinet check
```

### Deployment

```bash
# Deploy to testnet
clarinet deploy --testnet

# Deploy to mainnet
clarinet deploy --mainnet
```

## Usage Examples

### Creating a Portfolio

```javascript
// Example: Create a balanced portfolio with 4 tokens
const tokens = [
  'SP3FBR2AGK5H9QBDH3EEN6DF8EK8JY7RX8QJ5SVTE.sip-010-trait-ft-standard',
  'SP2TZK01NKDC89J6TA56SA47SDF7RTHYEQ79AAB9A.wrapped-bitcoin',
  'SP3K8BC0PPEVCV7NZ6QSRWPQ2JE9E5B6N3PA0KBR9.alex-token',
  'SP1H1733V5MZ3SZ9XRW9FKYGEZT0JDGEB8Y634C7R.miamicoin-token'
];

const percentages = [2500, 2500, 2500, 2500]; // 25% each in basis points

const result = await contractCall({
  contractAddress: 'SP...', // Contract address
  contractName: 'stacksfolio',
  functionName: 'create-portfolio',
  functionArgs: [
    listCV(tokens.map(t => standardPrincipalCV(t))),
    listCV(percentages.map(p => uintCV(p)))
  ],
  senderKey: privateKey,
});
```

### Rebalancing a Portfolio

```javascript
const portfolioId = 1;

const result = await contractCall({
  contractAddress: 'SP...', // Contract address
  contractName: 'stacksfolio',
  functionName: 'rebalance-portfolio',
  functionArgs: [uintCV(portfolioId)],
  senderKey: privateKey,
});
```

### Querying Portfolio Data

```javascript
// Get portfolio details
const portfolio = await contractCall({
  contractAddress: 'SP...',
  contractName: 'stacksfolio',
  functionName: 'get-portfolio',
  functionArgs: [uintCV(portfolioId)],
});

// Get user's portfolios
const userPortfolios = await contractCall({
  contractAddress: 'SP...',
  contractName: 'stacksfolio',
  functionName: 'get-user-portfolios',
  functionArgs: [standardPrincipalCV(userAddress)],
});
```

## Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| 100 | ERR-NOT-AUTHORIZED | Unauthorized access attempt |
| 101 | ERR-INVALID-PORTFOLIO | Portfolio doesn't exist or is invalid |
| 102 | ERR-INSUFFICIENT-BALANCE | Insufficient funds for operation |
| 103 | ERR-INVALID-TOKEN | Invalid token address provided |
| 104 | ERR-REBALANCE-FAILED | Portfolio rebalancing operation failed |
| 105 | ERR-PORTFOLIO-EXISTS | Portfolio already exists |
| 106 | ERR-INVALID-PERCENTAGE | Invalid allocation percentage |
| 107 | ERR-MAX-TOKENS-EXCEEDED | Exceeded maximum allowed tokens (10) |
| 108 | ERR-LENGTH-MISMATCH | Mismatch in input array lengths |
| 109 | ERR-USER-STORAGE-FAILED | Failed to update user storage |
| 110 | ERR-INVALID-TOKEN-ID | Invalid token ID in portfolio |

## Protocol Configuration

- **Maximum Tokens per Portfolio**: 10
- **Minimum Tokens per Portfolio**: 2 (for diversification)
- **Protocol Fee**: 0.25% (25 basis points)
- **Basis Points System**: 10,000 basis points = 100%
- **Maximum User Portfolios**: 20

## Security Considerations

- **Non-Custodial Design**: Users maintain full control of their assets
- **Access Control**: Portfolio operations restricted to portfolio owners
- **Input Validation**: Comprehensive validation of all user inputs
- **Percentage Validation**: Ensures allocations sum to exactly 100%
- **Token Limits**: Prevents excessive gas consumption with token limits

## Testing

```bash
# Run all tests
clarinet test

# Run specific test file
clarinet test tests/stacksfolio_test.ts

# Coverage report
clarinet test --coverage
```

## Contributing

1. Fork the repository
2. Create a feature branch: `git checkout -b feature/new-feature`
3. Commit changes: `git commit -am 'Add new feature'`
4. Push to branch: `git push origin feature/new-feature`
5. Submit a pull request

## License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.

## Roadmap

- [ ] Advanced rebalancing strategies
- [ ] Integration with major DEXs
- [ ] Portfolio performance analytics
- [ ] Social trading features
- [ ] Cross-chain asset support
- [ ] Automated DCA strategies
