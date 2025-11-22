# Dexmail Contract Deployment Guide

## Prerequisites

1. **Get Base Sepolia ETH**: You'll need some ETH for gas fees
   - Visit Base Sepolia faucet: https://www.coinbase.com/faucets/base-ethereum-sepolia-faucet
   - Or use: https://faucet.quicknode.com/base/sepolia

2. **Get a private key**: Export your wallet's private key (keep it secure!)

3. **Get a Basescan API key** (optional, for contract verification):
   - Visit: https://basescan.org/apis
   - Create an account and get your API key

## Setup Environment

1. Copy the environment template:
```bash
cp .env.example .env
```

2. Edit the `.env` file with your values:
```bash
nano .env
```

Fill in:
- `PRIVATE_KEY`: Your wallet's private key (without 0x prefix)
- `TRUSTED_RELAYER`: Your backend service address (for now, use your wallet address)
- `BASESCAN_API_KEY`: Your Basescan API key for verification

## Deploy

### Option 1: Deploy to Base Sepolia
```bash
# Deploy without verification
forge script script/Deploy.s.sol:Deploy --rpc-url https://sepolia.base.org --broadcast

# Deploy with verification
forge script script/Deploy.s.sol:Deploy --rpc-url https://sepolia.base.org --broadcast --verify --etherscan-api-key $BASESCAN_API_KEY
```

### Option 2: Use the Makefile
```bash
# Deploy to Base Sepolia
make deploy-sepolia

# Deploy and verify to Base Sepolia  
make deploy-verify-sepolia
```

## After Deployment

1. Save the deployed contract address from the terminal output
2. Update your frontend/backend with the new contract address
3. Export the ABI for your frontend:
```bash
make export-abi
```

## Testnet Details

- **Network**: Base Sepolia
- **Chain ID**: 84532
- **RPC URL**: https://sepolia.base.org
- **Block Explorer**: https://sepolia.basescan.org
- **Faucet**: https://www.coinbase.com/faucets/base-ethereum-sepolia-faucet

## Contract Features

The deployed BaseMailer contract includes:
- Email-based wallet creation with CREATE2 deterministic addresses
- Send crypto (ETH/ERC20/NFT) to email addresses
- Email registration and indexing
- Mail indexing with IPFS CID storage
- Account Abstraction ready with EmailWallet contracts