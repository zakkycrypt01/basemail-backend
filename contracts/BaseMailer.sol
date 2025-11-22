// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

library Create2 {
    /**
     * @dev Deploys a contract using CREATE2. Reverts on failure.
     */
    function deploy(uint256 amount, bytes32 salt, bytes memory bytecode) internal returns (address) {
        address addr;
        require(address(this).balance >= amount, "Create2: insufficient balance");
        require(bytecode.length != 0, "Create2: bytecode length is zero");
        assembly {
            addr := create2(amount, add(bytecode, 0x20), mload(bytecode), salt)
        }
        require(addr != address(0), "Create2: failed deploy");
        return addr;
    }

    /**
     * @dev Computes the address for a contract deployed using CREATE2 (with deployer = address(0)).
     */
    function computeAddress(bytes32 salt, bytes32 bytecodeHash) internal pure returns (address) {
        return computeAddress(salt, bytecodeHash, address(0));
    }

    /**
     * @dev Computes the address for a contract deployed using CREATE2.
     */
    function computeAddress(bytes32 salt, bytes32 bytecodeHash, address deployer) internal pure returns (address) {
        bytes32 _data = keccak256(abi.encodePacked(bytes1(0xff), deployer, salt, bytecodeHash));
        return address(uint160(uint256(_data)));
    }
}

interface IERC20 {
    function transferFrom(address from, address to, uint256 amount) external returns (bool);
    function transfer(address to, uint256 amount) external returns (bool);
    function balanceOf(address account) external view returns (uint256);
}

interface IERC721 {
    function transferFrom(address from, address to, uint256 tokenId) external;
    function ownerOf(uint256 tokenId) external view returns (address);
    // Note: ERC721 transferFrom does not return a boolean value
}

interface IEntryPoint {
    struct UserOperation {
        address sender;
        uint256 nonce;
        bytes initCode;
        bytes callData;
        uint256 callGasLimit;
        uint256 verificationGasLimit;
        uint256 preVerificationGas;
        uint256 maxFeePerGas;
        uint256 maxPriorityFeePerGas;
        bytes paymasterAndData;
        bytes signature;
    }
}

/**
 * @title EmailWallet
 * @notice Smart contract wallet for email-based accounts with ERC-4337 support
 */
contract EmailWallet {
    address public owner;
    address public immutable FACTORY;
    
    event WalletInitialized(address indexed owner);
    event OwnerChanged(address indexed newOwner);
    
    modifier onlyOwnerOrEntryPoint() {
        require(msg.sender == owner || msg.sender == FACTORY, "Not authorized");
        _;
    }
    
    constructor(address _factory) {
        FACTORY = _factory;
    }
    
    function initialize(address _owner) external {
        require(msg.sender == FACTORY, "Only factory");
        require(owner == address(0), "Already initialized");
        owner = _owner;
        emit WalletInitialized(_owner);
    }
    
    function execute(
        address dest,
        uint256 value,
        bytes calldata func
    ) external onlyOwnerOrEntryPoint {
        (bool success, ) = dest.call{value: value}(func);
        require(success, "Execution failed");
    }
    
    function changeOwner(address newOwner) external {
        require(msg.sender == owner, "Only owner");
        owner = newOwner;
        emit OwnerChanged(newOwner);
    }
    
    receive() external payable {}
}

/**
 * @title BaseMailer
 * @notice Enhanced email-crypto system with Account Abstraction support
 */
contract BaseMailer {
    struct Mail {
        bytes32 cid;
        address sender;
        string recipientEmail;
        uint256 timestamp;
        bool isExternal;
        bool hasCrypto;
    }
    
    struct CryptoTransfer {
        address token;
        uint256 amount;
        bool isNft;
        address sender;
        string recipientEmail;
        uint256 timestamp;
        bool claimed;
    }
    
    // Email registration
    mapping(string => address) public emailOwner;
    mapping(address => string) public addressToEmail;
    
    // Mail inbox
    mapping(string => uint256[]) public inbox;
    Mail[] public mails;
    
    // Email-to-wallet mapping
    mapping(bytes32 => address) public emailToWallet;
    mapping(bytes32 => CryptoTransfer[]) public pendingTransfers;
    mapping(address => bool) public isWalletDeployed;
    
    // Trusted relayer for email verification
    address public trustedRelayer;
    
    // Gas sponsorship
    mapping(address => bool) public authorizedRelayers;
    address public owner;
    
    event EmailRegistered(string email, address owner);
    event MailSent(uint256 mailId, address sender, string recipient, bytes32 cid);
    event CryptoSent(bytes32 indexed emailHash, address token, uint256 amount, address sender);
    event WalletCreated(bytes32 indexed emailHash, address walletAddress);
    event WalletClaimed(bytes32 indexed emailHash, address walletAddress, address claimant);
    event RelayerAuthorized(address relayer, bool authorized);
    
    modifier onlyOwner() {
        require(msg.sender == owner, "Not owner");
        _;
    }
    
    modifier onlyRelayer() {
        require(authorizedRelayers[msg.sender], "Not authorized relayer");
        _;
    }
    
    constructor(address _trustedRelayer) {
        owner = msg.sender;
        trustedRelayer = _trustedRelayer;
        authorizedRelayers[msg.sender] = true;
        authorizedRelayers[_trustedRelayer] = true;
    }
    
    // ============ EMAIL REGISTRATION ============
    
    function registerEmail(string calldata email) external {
        require(emailOwner[email] == address(0), "Email taken");
        emailOwner[email] = msg.sender;
        addressToEmail[msg.sender] = email;
        emit EmailRegistered(email, msg.sender);
    }
    
    function registerEmailWithPassword(
        string calldata email,
        address userAddress
    ) external onlyRelayer {
        require(emailOwner[email] == address(0), "Email taken");
        emailOwner[email] = userAddress;
        addressToEmail[userAddress] = email;
        emit EmailRegistered(email, userAddress);
    }
    
    // ============ MAIL INDEXING ============
    
    function indexMail(
        bytes32 cid,
        string calldata recipientEmail,
        bool isExternal,
        bool hasCrypto
    ) external {
        uint256 mailId = mails.length;
        
        mails.push(Mail({
            cid: cid,
            sender: msg.sender,
            recipientEmail: recipientEmail,
            timestamp: block.timestamp,
            isExternal: isExternal,
            hasCrypto: hasCrypto
        }));
        
        inbox[recipientEmail].push(mailId);
        
        emit MailSent(mailId, msg.sender, recipientEmail, cid);
    }
    
    function getInbox(string calldata email) external view returns (uint256[] memory) {
        return inbox[email];
    }
    
    function getMail(uint256 mailId) external view returns (Mail memory) {
        require(mailId < mails.length, "Invalid mail ID");
        return mails[mailId];
    }
    
    // ============ SMART WALLET FACTORY ============
    
    /**
     * @notice Compute deterministic wallet address for email
     * @param email Email address
     */
    function computeWalletAddress(string calldata email) public view returns (address) {
        bytes32 emailHash = keccak256(abi.encodePacked(email));
        bytes32 salt = emailHash;
        
        bytes memory bytecode = abi.encodePacked(
            type(EmailWallet).creationCode,
            abi.encode(address(this))
        );
        
        return Create2.computeAddress(salt, keccak256(bytecode), address(this));
    }
    
    /**
     * @notice Get deterministic wallet address using email hash
     */
    function getWalletAddress(bytes32 emailHash) public view returns (address) {
        bytes32 salt = emailHash;
        bytes memory bytecode = abi.encodePacked(
            type(EmailWallet).creationCode,
            abi.encode(address(this))
        );
        
        return Create2.computeAddress(salt, keccak256(bytecode), address(this));
    }
    
    // ============ CRYPTO TRANSFERS ============
    
    function computeWalletHash(string calldata email) public pure returns (bytes32) {
        return keccak256(abi.encodePacked(email));
    }
    
    /**
     * @notice Send crypto to an email address
     * @param emailHash Keccak256 hash of recipient email
     * @param token ERC20 token address (address(0) for ETH)
     * @param amount Amount to send
     */
    function sendToEmail(
        bytes32 emailHash,
        address token,
        uint256 amount
    ) external payable {
        require(amount > 0, "Amount must be > 0");
        
        address walletAddress = getWalletAddress(emailHash);
        
        // Transfer funds directly to deterministic wallet address
        if (token == address(0)) {
            // ETH transfer
            require(msg.value == amount, "Incorrect ETH amount");
            (bool success, ) = walletAddress.call{value: amount}("");
            require(success, "ETH transfer failed");
        } else {
            // ERC20 transfer
            require(IERC20(token).transferFrom(msg.sender, walletAddress, amount), "ERC20 transfer failed");
        }
        
        // Record pending claim
        pendingTransfers[emailHash].push(CryptoTransfer({
            token: token,
            amount: amount,
            isNft: false,
            sender: msg.sender,
            recipientEmail: "",
            timestamp: block.timestamp,
            claimed: false
        }));
        
        emit CryptoSent(emailHash, token, amount, msg.sender);
    }
    
    /**
     * @notice Send NFT to email address
     */
    function sendNftToEmail(
        bytes32 emailHash,
        address nftContract,
        uint256 tokenId
    ) external {
        address walletAddress = getWalletAddress(emailHash);
        
        // Verify sender owns the NFT before transfer
        require(IERC721(nftContract).ownerOf(tokenId) == msg.sender, "Not NFT owner");
        
        // Transfer NFT directly to deterministic wallet
        try IERC721(nftContract).transferFrom(msg.sender, walletAddress, tokenId) {
            // Verify transfer was successful
            require(IERC721(nftContract).ownerOf(tokenId) == walletAddress, "NFT transfer failed");
        } catch {
            revert("NFT transfer failed");
        }
        
        // Record pending claim
        pendingTransfers[emailHash].push(CryptoTransfer({
            token: nftContract,
            amount: tokenId,
            isNft: true,
            sender: msg.sender,
            recipientEmail: "",
            timestamp: block.timestamp,
            claimed: false
        }));
        
        emit CryptoSent(emailHash, nftContract, tokenId, msg.sender);
    }
    
    function sendCryptoToEmail(
        string calldata recipientEmail,
        address token,
        uint256 amount,
        bool isNft
    ) external payable {
        require(amount > 0, "Amount must be > 0");
        
        // compute keccak256 hash of the recipient email (bytes32)
        bytes32 emailHash = keccak256(abi.encodePacked(recipientEmail));
        
        // Use deterministic wallet address from getWalletAddress
        address walletAddress = getWalletAddress(emailHash);
        
        // Transfer assets
        if (isNft) {
            // Verify sender owns the NFT before transfer
            require(IERC721(token).ownerOf(amount) == msg.sender, "Not NFT owner");
            
            // NFT transfer with try-catch
            try IERC721(token).transferFrom(msg.sender, walletAddress, amount) {
                // Verify transfer was successful
                require(IERC721(token).ownerOf(amount) == walletAddress, "NFT transfer failed");
            } catch {
                revert("NFT transfer failed");
            }
        } else if (token == address(0)) {
            // ETH transfer
            require(msg.value == amount, "Incorrect ETH amount");
            (bool success, ) = walletAddress.call{value: amount}("");
            require(success, "ETH transfer failed");
        } else {
            // ERC20 transfer
            require(IERC20(token).transferFrom(msg.sender, walletAddress, amount), "ERC20 transfer failed");
        }
        
        // Record transfer
        pendingTransfers[emailHash].push(CryptoTransfer({
            token: token,
            amount: amount,
            isNft: isNft,
            sender: msg.sender,
            recipientEmail: recipientEmail,
            timestamp: block.timestamp,
            claimed: false
        }));
        
        emit CryptoSent(emailHash, token, amount, msg.sender);
    }
    
    
    function getPendingTransfers(string calldata email) 
        external 
        view 
        returns (CryptoTransfer[] memory) 
    {
        bytes32 emailHash = keccak256(abi.encodePacked(email));
        return pendingTransfers[emailHash];
    }
    
    function getPendingTransfersByHash(bytes32 emailHash) 
        external 
        view 
        returns (CryptoTransfer[] memory) 
    {
        return pendingTransfers[emailHash];
    }
    
    /**
     * @notice Deploy wallet and transfer ownership to claimant
     * @param email Plaintext email (verified off-chain)
     * @param claimantOwner Address that will control the wallet
     * @param verificationProof Off-chain signature proving email ownership
     */
    function claimWallet(
        string calldata email,
        address claimantOwner,
        bytes calldata verificationProof
    ) external onlyRelayer {
        bytes32 emailHash = keccak256(abi.encodePacked(email));
        
        require(
            verifyEmailOwnership(email, claimantOwner, verificationProof),
            "Invalid email verification"
        );
        
        // Check if wallet already deployed
        address walletAddress = getWalletAddress(emailHash);
        require(!isWalletDeployed[walletAddress], "Wallet already claimed");
        
        // Deploy the wallet using CREATE2
        bytes memory bytecode = abi.encodePacked(
            type(EmailWallet).creationCode,
            abi.encode(address(this))
        );
        
        address deployedWallet = Create2.deploy(0, emailHash, bytecode);
        require(deployedWallet == walletAddress, "Deployment address mismatch");
        
        // Initialize the wallet
        EmailWallet(payable(deployedWallet)).initialize(claimantOwner);
        
        emailToWallet[emailHash] = walletAddress;
        isWalletDeployed[walletAddress] = true;
        
        // Mark all transfers as claimed
        CryptoTransfer[] storage transfers = pendingTransfers[emailHash];
        for (uint256 i = 0; i < transfers.length; i++) {
            transfers[i].claimed = true;
        }
        
        // Register email to address mapping
        emailOwner[email] = claimantOwner;
        addressToEmail[claimantOwner] = email;
        
        emit WalletCreated(emailHash, walletAddress);
        emit WalletClaimed(emailHash, walletAddress, claimantOwner);
        emit EmailRegistered(email, claimantOwner);
    }
    
    /**
     * @notice Verify email ownership (called by relayer with off-chain proof)
     */
    function verifyEmailOwnership(
        string calldata email,
        address claimant,
        bytes calldata proof
    ) internal view returns (bool) {
        // Verify signature from trusted relayer that confirmed email ownership
        bytes32 messageHash = keccak256(abi.encodePacked(email, claimant));
        address signer = recoverSigner(messageHash, proof);
        
        // Check if signer is authorized relayer
        return signer == trustedRelayer;
    }
    
    function recoverSigner(bytes32 messageHash, bytes memory signature)
        internal
        pure
        returns (address)
    {
        bytes32 ethSignedMessageHash = keccak256(
            abi.encodePacked("\x19Ethereum Signed Message:\n32", messageHash)
        );
        
        (bytes32 r, bytes32 s, uint8 v) = splitSignature(signature);
        return ecrecover(ethSignedMessageHash, v, r, s);
    }
    
    function splitSignature(bytes memory signature)
        internal
        pure
        returns (bytes32 r, bytes32 s, uint8 v)
    {
        require(signature.length == 65, "Invalid signature length");
        
        assembly {
            r := mload(add(signature, 32))
            s := mload(add(signature, 64))
            v := byte(0, mload(add(signature, 96)))
        }
    }
    
    
    // ============ ADMIN FUNCTIONS ============
    
    function authorizeRelayer(address relayer, bool authorized) external onlyOwner {
        authorizedRelayers[relayer] = authorized;
        emit RelayerAuthorized(relayer, authorized);
    }
    
    function setTrustedRelayer(address newRelayer) external onlyOwner {
        trustedRelayer = newRelayer;
        authorizedRelayers[newRelayer] = true;
    }
    
    function withdrawFees() external onlyOwner {
        payable(owner).transfer(address(this).balance);
    }
    
    // ============ VIEW FUNCTIONS ============
    
    function isEmailRegistered(string calldata email) external view returns (bool) {
        return emailOwner[email] != address(0);
    }
    
    function getEmailOwner(string calldata email) external view returns (address) {
        return emailOwner[email];
    }
    
    function getAddressEmail(address addr) external view returns (string memory) {
        return addressToEmail[addr];
    }
}