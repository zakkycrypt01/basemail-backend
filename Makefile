# Dexmail Contracts Makefile

# Load environment variables
include .env
export

# Default network
NETWORK ?= base_sepolia

# Build contracts
build:
	forge build

# Run tests
test:
	forge test -vvv

# Clean build artifacts
clean:
	forge clean

# Install dependencies
install:
	forge install

# Deploy to Base Sepolia
deploy-sepolia:
	forge script script/Deploy.s.sol:Deploy --rpc-url ${BASE_SEPOLIA_RPC_URL} --broadcast --verify

# Deploy and verify to Base Sepolia
deploy-verify-sepolia:
	forge script script/Deploy.s.sol:Deploy --rpc-url ${BASE_SEPOLIA_RPC_URL} --broadcast --verify --etherscan-api-key ${BASESCAN_API_KEY}

# Deploy to local anvil (for testing)
deploy-local:
	forge script script/Deploy.s.sol:Deploy --rpc-url http://localhost:8545 --broadcast

# Start local anvil node
anvil:
	anvil --host 0.0.0.0 --port 8545

# Format code
fmt:
	forge fmt

# Generate gas report
gas:
	forge test --gas-report

# Export ABI
export-abi:
	./export-abi.sh

.PHONY: build test clean install deploy-sepolia deploy-verify-sepolia deploy-local anvil fmt gas export-abi