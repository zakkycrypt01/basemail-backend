#!/bin/bash

# Export ABIs from compiled contracts

echo "Exporting ABIs..."

# Create output directories
mkdir -p src/abi

# Export BaseMailer ABI
jq '.abi' out/BaseMailer.sol/BaseMailer.json > src/abi/BaseMailer.json

# Export EmailWallet ABI  
jq '.abi' out/BaseMailer.sol/EmailWallet.json > src/abi/EmailWallet.json

# Generate TypeScript ABI exports
cat > src/abi.ts << 'EOF'
import BaseMailerABI from './abi/BaseMailer.json';
import EmailWalletABI from './abi/EmailWallet.json';

export { BaseMailerABI, EmailWalletABI };

export const CONTRACTS = {
  BaseMailer: BaseMailerABI,
  EmailWallet: EmailWalletABI,
} as const;

export type ContractName = keyof typeof CONTRACTS;
EOF

echo "ABIs exported to src/abi/"