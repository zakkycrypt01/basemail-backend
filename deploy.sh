#!/bin/bash

# Dexmail Deployment Script for Base Sepolia

echo "🚀 Dexmail Contract Deployment to Base Sepolia"
echo "=============================================="

# Check if .env file exists
if [ ! -f .env ]; then
    echo "❌ .env file not found!"
    echo "📋 Please copy .env.example to .env and fill in your values:"
    echo "   cp .env.example .env"
    echo "   nano .env"
    exit 1
fi

# Load environment variables
source .env

# Validate required variables
if [ -z "$PRIVATE_KEY" ] || [ "$PRIVATE_KEY" == "your_private_key_here" ]; then
    echo "❌ PRIVATE_KEY not set in .env file"
    exit 1
fi

if [ -z "$TRUSTED_RELAYER" ] || [ "$TRUSTED_RELAYER" == "0x0000000000000000000000000000000000000000" ]; then
    echo "❌ TRUSTED_RELAYER not set in .env file"
    exit 1
fi

echo "✅ Environment variables loaded"
echo "📍 Trusted Relayer: $TRUSTED_RELAYER"
echo ""

# Build contracts
echo "🔨 Building contracts..."
forge build
if [ $? -ne 0 ]; then
    echo "❌ Build failed"
    exit 1
fi
echo "✅ Build successful"

# Run tests
echo "🧪 Running tests..."
forge test
if [ $? -ne 0 ]; then
    echo "❌ Tests failed"
    exit 1
fi
echo "✅ All tests passed"

# Deploy
echo "🚀 Deploying to Base Sepolia..."
if [ -n "$BASESCAN_API_KEY" ] && [ "$BASESCAN_API_KEY" != "your_basescan_api_key_here" ]; then
    echo "📋 Deploying with contract verification..."
    forge script script/Deploy.s.sol:Deploy \
        --rpc-url https://sepolia.base.org \
        --broadcast \
        --verify \
        --etherscan-api-key $BASESCAN_API_KEY
else
    echo "📋 Deploying without verification (no Basescan API key)..."
    forge script script/Deploy.s.sol:Deploy \
        --rpc-url https://sepolia.base.org \
        --broadcast
fi

if [ $? -eq 0 ]; then
    echo ""
    echo "🎉 Deployment successful!"
    echo "📋 Check the output above for your contract address"
    echo "🔗 View on Basescan: https://sepolia.basescan.org"
    
    # Export ABIs
    echo "📄 Exporting ABIs..."
    ./export-abi.sh
    echo "✅ ABIs exported to src/abi/"
else
    echo "❌ Deployment failed"
    exit 1
fi