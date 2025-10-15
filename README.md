# Crop NFT Registry 🌾

A decentralized smart contract system for tracking farm produce origin through Non-Fungible Tokens (NFTs). This project enables farmers, distributors, and consumers to verify the authenticity and traceability of agricultural products on the Stacks blockchain.

## Overview

The Crop NFT Registry consists of two main smart contracts:

1. **crop-registry.clar** - Core NFT contract for minting and managing crop tokens
2. **crop-marketplace.clar** - Marketplace contract for trading crop NFTs

## Features

### Core Registry Features
- **Mint Crop NFTs**: Farmers can mint unique NFTs representing their produce
- **Origin Tracking**: Each NFT contains detailed origin information including farm location, harvest date, and crop type
- **Ownership Management**: Track ownership transfer throughout the supply chain
- **Metadata Storage**: Store comprehensive crop information on-chain
- **Batch Management**: Group related crops into batches for easier tracking

### Marketplace Features
- **List Crops for Sale**: Farmers and distributors can list crops for sale
- **Purchase Crops**: Buyers can purchase crop NFTs with STX tokens
- **Price Discovery**: Dynamic pricing based on market conditions
- **Transaction History**: Complete audit trail of all transactions

## Smart Contract Architecture

### Crop Registry Contract

The main registry contract manages:
- **Token IDs**: Unique identifiers for each crop NFT
- **Crop Metadata**: Origin data, harvest information, and quality metrics
- **Ownership Records**: Current and historical ownership data
- **Batch Tracking**: Grouping of related crop NFTs

### Marketplace Contract

The marketplace contract handles:
- **Listings Management**: Active and completed sale listings
- **Payment Processing**: STX token transfers for purchases
- **Commission Handling**: Platform fees for marketplace operations
- **Trade History**: Complete record of all marketplace transactions

## Data Structures

### Crop NFT Metadata
```clarity
{
  crop-type: (string-ascii 64),
  farm-name: (string-ascii 128),
  farm-location: (string-ascii 256),
  harvest-date: uint,
  batch-id: uint,
  quality-grade: (string-ascii 16),
  organic-certified: bool,
  quantity: uint,
  unit: (string-ascii 16)
}
```

### Marketplace Listing
```clarity
{
  token-id: uint,
  seller: principal,
  price: uint,
  listed-at: uint,
  active: bool
}
```

## Getting Started

### Prerequisites
- [Clarinet](https://github.com/hirosystems/clarinet) installed
- Node.js (for testing)
- Stacks Wallet for mainnet deployment

### Installation

1. Clone the repository:
```bash
git clone <repository-url>
cd CropNFT
```

2. Install dependencies:
```bash
npm install
```

3. Check contract syntax:
```bash
clarinet check
```

4. Run tests:
```bash
clarinet test
```

### Usage Examples

#### Minting a Crop NFT
```clarity
(contract-call? .crop-registry mint-crop 
  "Organic Tomatoes"
  "Green Valley Farm"
  "California, USA"
  u1640995200  ;; harvest date
  u1           ;; batch id
  "Grade A"
  true         ;; organic certified
  u1000        ;; quantity
  "lbs"        ;; unit
)
```

#### Listing Crop for Sale
```clarity
(contract-call? .crop-marketplace list-crop u1 u500000) ;; List token #1 for 0.5 STX
```

#### Purchasing a Crop
```clarity
(contract-call? .crop-marketplace purchase-crop u1) ;; Purchase token #1
```

## Contract Functions

### Crop Registry Functions

#### Public Functions
- `mint-crop`: Create a new crop NFT with origin data
- `transfer-crop`: Transfer ownership of a crop NFT
- `update-crop-location`: Update the current location of a crop
- `set-batch-info`: Set information for a crop batch
- `get-crop-data`: Retrieve crop metadata
- `get-owner`: Get current owner of a crop NFT
- `get-last-token-id`: Get the latest minted token ID

#### Read-Only Functions
- `get-crop-info`: Get complete crop information
- `get-batch-crops`: Get all crops in a specific batch
- `get-crops-by-owner`: Get all crops owned by a principal
- `get-crop-history`: Get ownership history of a crop

### Marketplace Functions

#### Public Functions
- `list-crop`: List a crop NFT for sale
- `purchase-crop`: Purchase a listed crop NFT
- `update-listing-price`: Change the price of a listing
- `cancel-listing`: Remove a crop from sale
- `set-marketplace-fee`: Admin function to set fees

#### Read-Only Functions
- `get-listing`: Get details of a marketplace listing
- `get-active-listings`: Get all active marketplace listings
- `get-listing-price`: Get the current price of a listed crop
- `get-marketplace-stats`: Get marketplace statistics

## Security Features

- **Access Control**: Only crop owners can transfer or update their NFTs
- **Input Validation**: All inputs are validated for correct format and ranges
- **Safe Arithmetic**: All mathematical operations use safe arithmetic functions
- **Ownership Verification**: Multiple layers of ownership verification

## Testing

The project includes comprehensive tests for both contracts:

```bash
# Run all tests
clarinet test

# Run specific test file
clarinet test tests/crop-registry_test.ts
```

## Deployment

### Local Development
```bash
clarinet integrate
```

### Testnet Deployment
1. Update `settings/Testnet.toml` with your configuration
2. Deploy using Clarinet or Hiro Platform

### Mainnet Deployment
1. Update `settings/Mainnet.toml` with production configuration
2. Deploy using Clarinet or Hiro Platform

## Contributing

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Add tests for new functionality
5. Ensure all tests pass
6. Submit a pull request

## License

This project is licensed under the MIT License - see the LICENSE file for details.

## Support

For questions and support, please open an issue on the GitHub repository.

## Roadmap

- [ ] Mobile app integration
- [ ] IPFS integration for large metadata
- [ ] Multi-chain support
- [ ] Advanced analytics dashboard
- [ ] Automated quality verification integration

---

Built with ❤️ for sustainable agriculture and blockchain transparency.