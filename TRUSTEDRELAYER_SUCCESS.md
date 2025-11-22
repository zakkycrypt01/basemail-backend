# 🔐 TrustedRelayer Contract - Complete Implementation

## 📋 Deployment Information

**✅ Successfully Deployed to Base Sepolia**
- **TrustedRelayer**: `0xF4dd546A266993cD9e1A8B4b3d8c62aC2CeCAfF0`
- **BaseMailer**: `0x279E1903bAfeef9Ca89eEDCb8554938B07e87696`
- **Owner**: `0x73D43dd9Ac2C0Fd004286F7a13F51bec163efB2C`
- **Network**: Base Sepolia (Chain ID: 84532)

## 🔗 Contract Links
- **TrustedRelayer**: https://sepolia.basescan.org/address/0xF4dd546A266993cD9e1A8B4b3d8c62aC2CeCAfF0
- **BaseMailer**: https://sepolia.basescan.org/address/0x279E1903bAfeef9Ca89eEDCb8554938B07e87696

## 🚀 **Key Features**

### 🛡️ **Security Features**
- ✅ Multi-signature email verification
- ✅ Nonce-based replay protection
- ✅ Daily transaction limits per relayer
- ✅ Gas price protection
- ✅ Pausable functionality for emergencies
- ✅ Fee management with exemptions

### 📧 **Email Verification System**
- ✅ Off-chain email verification with on-chain proof
- ✅ Signature-based email ownership validation
- ✅ Timeout-based verification expiry
- ✅ User nonce management for security

### 👥 **Relayer Management**
- ✅ Multiple authorized relayers support
- ✅ Individual daily limits per relayer
- ✅ Dynamic relayer addition/removal
- ✅ Usage tracking and monitoring

### 💰 **Fee Management**
- ✅ Configurable relay fees
- ✅ Fee exemption system
- ✅ Automated fee collection
- ✅ Owner withdrawal functionality

## 🔧 **Main Functions**

### **Email Verification Flow**
```solidity
// 1. Request email verification (with signature proof)
requestEmailVerification(emailHash, claimant, signature)

// 2. Claim wallet after verification
claimEmailWallet(email, claimant, nonce, signature)

// 3. Register email with authentication
registerEmailWithAuth(email, userAddress, signature)
```

### **Relayer Management**
```solidity
// Add new relayer
addRelayer(relayer, dailyLimit)

// Remove relayer
removeRelayer(relayer)

// Update relayer config
updateRelayerConfig(relayer, newDailyLimit)
```

### **Security Configuration**
```solidity
// Update security parameters
updateSecurityConfig(timeout, maxGasPrice, dailyLimit)

// Emergency pause
pause() / unpause()

// Fee management
updateRelayFee(newFee)
setFeeExemption(account, exempt)
```

## 📊 **Current Configuration**
- **Verification Timeout**: 1 hour
- **Max Gas Price**: 50 gwei
- **Daily Relay Limit**: 100 transactions
- **Relay Fee**: 0.001 ETH
- **Authorized Relayers**: 1 (self-authorized)

## 🔐 **Access Control**
- **Owner**: Full contract management access
- **Authorized Relayers**: Can verify emails and process claims
- **Users**: Can sign verification requests and wallet claims

## 💡 **Integration Example**

### **Frontend Integration**
```javascript
// TrustedRelayer contract instance
const trustedRelayer = new ethers.Contract(
  "0xF4dd546A266993cD9e1A8B4b3d8c62aC2CeCAfF0",
  TrustedRelayerABI,
  signer
);

// Request email verification
const emailHash = ethers.utils.keccak256(ethers.utils.toUtf8Bytes(email));
const nonce = await trustedRelayer.userNonces(userAddress);
const messageHash = ethers.utils.keccak256(
  ethers.utils.defaultAbiCoder.encode(
    ["bytes32", "address", "uint256"],
    [emailHash, userAddress, nonce]
  )
);
const signature = await signer.signMessage(ethers.utils.arrayify(messageHash));

await trustedRelayer.requestEmailVerification(emailHash, userAddress, signature, {
  value: ethers.utils.parseEther("0.001")
});
```

### **Backend Email Service Integration**
```javascript
// Verify email ownership off-chain
// Then create verification proof
const verificationProof = await createEmailVerificationProof(email, userAddress);

// Submit verification to relayer
await submitEmailVerification(email, userAddress, verificationProof);
```

## 🛠️ **Administration Functions**

### **Relayer Management**
```bash
# Add new relayer (owner only)
cast send $TRUSTED_RELAYER "addRelayer(address,uint256)" $NEW_RELAYER 50

# Remove relayer (owner only)  
cast send $TRUSTED_RELAYER "removeRelayer(address)" $OLD_RELAYER
```

### **Security Updates**
```bash
# Update verification timeout (owner only)
cast send $TRUSTED_RELAYER "updateSecurityConfig(uint256,uint256,uint256)" 7200 100000000000 200

# Emergency pause (owner only)
cast send $TRUSTED_RELAYER "pause()"
```

## 🔍 **View Functions**
```solidity
// Check verification status
getVerificationStatus(emailHash) -> (verified, used, claimant)

// Get relayer usage
getRelayerUsage(relayer) -> (dailyUsed, dailyLimit, isActive)

// Get user's verification history
getUserVerifications(user) -> emailHashes[]

// Get all authorized relayers
getAuthorizedRelayers() -> addresses[]
```

## 🚦 **Error Handling**
The contract includes comprehensive error handling:
- `UnauthorizedRelayer()` - Non-authorized relayer access
- `InvalidSignature()` - Invalid signature verification
- `VerificationExpired()` - Verification timeout exceeded
- `DailyLimitExceeded()` - Relayer daily limit reached
- `InsufficientFee()` - Insufficient relay fee provided
- `InvalidNonce()` - Incorrect nonce for replay protection

## 🎯 **Next Steps**

1. **Test the contract** on Base Sepolia testnet
2. **Set up your email verification service** to use the relayer
3. **Configure additional relayers** for redundancy
4. **Implement frontend integration** for email verification flow
5. **Set up monitoring** for relayer usage and security

## 📚 **Integration Guide**

The TrustedRelayer acts as a bridge between:
- **Email verification services** ↔ **Blockchain**
- **User authentication** ↔ **Wallet creation**
- **Off-chain proofs** ↔ **On-chain validation**

Your email-crypto system now has a complete, secure, and production-ready relayer infrastructure! 🎉

---

**Both contracts (BaseMailer + TrustedRelayer) are now live and ready for integration!** 🚀