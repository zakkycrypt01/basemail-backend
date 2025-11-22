// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Test} from "forge-std/Test.sol";
import {TrustedRelayer} from "../contracts/TrustedRelayer.sol";
import {BaseMailer} from "../contracts/BaseMailer.sol";

contract TrustedRelayerTest is Test {
    TrustedRelayer public trustedRelayer;
    BaseMailer public baseMailer;
    
    address public owner = address(0x1234);
    address public relayer1 = address(0x5678);
    address public relayer2 = address(0x9ABC);
    address public user1 = address(0xDEF0);
    address public user2 = address(0x1111);
    
    uint256 constant PRIVATE_KEY_USER1 = 0x1234567890123456789012345678901234567890123456789012345678901234;
    uint256 constant PRIVATE_KEY_USER2 = 0x2345678901234567890123456789012345678901234567890123456789012345;
    
    function setUp() public {
        // Calculate addresses from private keys
        user1 = vm.addr(PRIVATE_KEY_USER1);
        user2 = vm.addr(PRIVATE_KEY_USER2);
        // Deploy BaseMailer first
        baseMailer = new BaseMailer(address(this));
        
        // Deploy TrustedRelayer
        vm.prank(owner);
        trustedRelayer = new TrustedRelayer(address(baseMailer), owner);
        
        // Set up BaseMailer to trust our relayer
        baseMailer.authorizeRelayer(address(trustedRelayer), true);
        baseMailer.setTrustedRelayer(address(trustedRelayer));
        
        // Add authorized relayers
        vm.startPrank(owner);
        trustedRelayer.addRelayer(relayer1, 50);
        trustedRelayer.addRelayer(relayer2, 100);
        vm.stopPrank();
    }
    
    function testDeployment() public {
        assertEq(address(trustedRelayer.baseMailer()), address(baseMailer));
        assertEq(trustedRelayer.owner(), owner);
        assertEq(trustedRelayer.verificationTimeout(), 1 hours);
        assertEq(trustedRelayer.relayFee(), 0.001 ether);
    }
    
    function testAddRelayer() public {
        address newRelayer = address(0x2222);
        
        vm.prank(owner);
        trustedRelayer.addRelayer(newRelayer, 75);
        
        (uint256 dailyUsed, uint256 dailyLimit, bool isActive) = trustedRelayer.getRelayerUsage(newRelayer);
        
        assertEq(dailyUsed, 0);
        assertEq(dailyLimit, 75);
        assertTrue(isActive);
        
        address[] memory relayers = trustedRelayer.getAuthorizedRelayers();
        assertEq(relayers.length, 3); // relayer1, relayer2, newRelayer
    }
    
    function testRemoveRelayer() public {
        vm.prank(owner);
        trustedRelayer.removeRelayer(relayer1);
        
        (,, bool isActive) = trustedRelayer.getRelayerUsage(relayer1);
        assertFalse(isActive);
        
        address[] memory relayers = trustedRelayer.getAuthorizedRelayers();
        assertEq(relayers.length, 1); // only relayer2 remains
    }
    
    function testEmailVerificationRequest() public {
        string memory email = "test@example.com";
        bytes32 emailHash = keccak256(abi.encodePacked(email));
        address claimant = user1;
        
        // Create signature for verification
        uint256 nonce = trustedRelayer.userNonces(claimant);
        bytes32 messageHash = keccak256(abi.encodePacked(emailHash, claimant, nonce));
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(PRIVATE_KEY_USER1, messageHash);
        bytes memory signature = abi.encodePacked(r, s, v);
        
        // Provide fee and request verification
        vm.deal(relayer1, 1 ether);
        vm.prank(relayer1);
        trustedRelayer.requestEmailVerification{value: 0.001 ether}(
            emailHash,
            claimant,
            signature
        );
        
        // Check verification status
        (bool verified, bool used, address storedClaimant) = trustedRelayer.getVerificationStatus(emailHash);
        assertTrue(verified);
        assertFalse(used);
        assertEq(storedClaimant, claimant);
        
        // Check user's verification history
        bytes32[] memory userVerifs = trustedRelayer.getUserVerifications(claimant);
        assertEq(userVerifs.length, 1);
        assertEq(userVerifs[0], emailHash);
    }
    
    function testClaimEmailWallet() public {
        // First, request email verification
        string memory email = "claim@example.com";
        bytes32 emailHash = keccak256(abi.encodePacked(email));
        address claimant = user1;
        
        // Request verification
        uint256 nonce = trustedRelayer.userNonces(claimant);
        bytes32 messageHash = keccak256(abi.encodePacked(emailHash, claimant, nonce));
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(PRIVATE_KEY_USER1, messageHash);
        bytes memory verifySignature = abi.encodePacked(r, s, v);
        
        vm.deal(relayer1, 1 ether);
        vm.prank(relayer1);
        trustedRelayer.requestEmailVerification{value: 0.001 ether}(
            emailHash,
            claimant,
            verifySignature
        );
        
        // Now claim the wallet
        uint256 claimNonce = trustedRelayer.userNonces(claimant);
        bytes32 claimMessageHash = keccak256(abi.encodePacked(
            "CLAIM_WALLET",
            email,
            claimant,
            claimNonce,
            address(trustedRelayer)
        ));
        
        (v, r, s) = vm.sign(PRIVATE_KEY_USER1, claimMessageHash);
        bytes memory claimSignature = abi.encodePacked(r, s, v);
        
        vm.prank(relayer1);
        trustedRelayer.claimEmailWallet(email, claimant, claimNonce, claimSignature);
        
        // Check that verification is now used
        (, bool used,) = trustedRelayer.getVerificationStatus(emailHash);
        assertTrue(used);
        
        // Check that email is registered in BaseMailer
        assertTrue(baseMailer.isEmailRegistered(email));
        assertEq(baseMailer.getEmailOwner(email), claimant);
    }
    
    function testRegisterEmailWithAuth() public {
        string memory email = "register@example.com";
        address userAddress = user1;
        
        // Create signature for registration
        uint256 nonce = trustedRelayer.userNonces(userAddress);
        bytes32 messageHash = keccak256(abi.encodePacked(
            "REGISTER_EMAIL",
            email,
            userAddress,
            nonce
        ));
        
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(PRIVATE_KEY_USER1, messageHash);
        bytes memory signature = abi.encodePacked(r, s, v);
        
        vm.prank(relayer1);
        trustedRelayer.registerEmailWithAuth(email, userAddress, signature);
        
        // Check that email is registered in BaseMailer
        assertTrue(baseMailer.isEmailRegistered(email));
        assertEq(baseMailer.getEmailOwner(email), userAddress);
    }
    
    function testDailyLimit() public {
        // Set a low daily limit for testing
        vm.prank(owner);
        trustedRelayer.updateRelayerConfig(relayer1, 2);
        
        string memory email1 = "limit1@example.com";
        string memory email2 = "limit2@example.com";
        string memory email3 = "limit3@example.com";
        
        bytes32 emailHash1 = keccak256(abi.encodePacked(email1));
        bytes32 emailHash2 = keccak256(abi.encodePacked(email2));
        bytes32 emailHash3 = keccak256(abi.encodePacked(email3));
        
        vm.deal(relayer1, 1 ether);
        
        // First two should succeed
        vm.startPrank(relayer1);
        
        uint256 nonce = trustedRelayer.userNonces(user1);
        bytes32 messageHash = keccak256(abi.encodePacked(emailHash1, user1, nonce));
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(PRIVATE_KEY_USER1, messageHash);
        bytes memory signature = abi.encodePacked(r, s, v);
        
        trustedRelayer.requestEmailVerification{value: 0.001 ether}(emailHash1, user1, signature);
        
        nonce = trustedRelayer.userNonces(user2);
        messageHash = keccak256(abi.encodePacked(emailHash2, user2, nonce));
        (v, r, s) = vm.sign(PRIVATE_KEY_USER2, messageHash);
        signature = abi.encodePacked(r, s, v);
        
        trustedRelayer.requestEmailVerification{value: 0.001 ether}(emailHash2, user2, signature);
        
        // Third should fail (daily limit exceeded)
        nonce = trustedRelayer.userNonces(user1);
        messageHash = keccak256(abi.encodePacked(emailHash3, user1, nonce));
        (v, r, s) = vm.sign(PRIVATE_KEY_USER1, messageHash);
        signature = abi.encodePacked(r, s, v);
        
        vm.expectRevert(TrustedRelayer.DailyLimitExceeded.selector);
        trustedRelayer.requestEmailVerification{value: 0.001 ether}(emailHash3, user1, signature);
        
        vm.stopPrank();
    }
    
    function testFeeExemption() public {
        // Set relayer1 as fee exempt
        vm.prank(owner);
        trustedRelayer.setFeeExemption(relayer1, true);
        
        string memory email = "freebie@example.com";
        bytes32 emailHash = keccak256(abi.encodePacked(email));
        
        uint256 nonce = trustedRelayer.userNonces(user1);
        bytes32 messageHash = keccak256(abi.encodePacked(emailHash, user1, nonce));
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(PRIVATE_KEY_USER1, messageHash);
        bytes memory signature = abi.encodePacked(r, s, v);
        
        // Should work without fee
        vm.prank(relayer1);
        trustedRelayer.requestEmailVerification(emailHash, user1, signature);
        
        (bool verified,,) = trustedRelayer.getVerificationStatus(emailHash);
        assertTrue(verified);
    }
    
    function testPauseUnpause() public {
        vm.prank(owner);
        trustedRelayer.pause();
        
        string memory email = "paused@example.com";
        bytes32 emailHash = keccak256(abi.encodePacked(email));
        
        uint256 nonce = trustedRelayer.userNonces(user1);
        bytes32 messageHash = keccak256(abi.encodePacked(emailHash, user1, nonce));
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(PRIVATE_KEY_USER1, messageHash);
        bytes memory signature = abi.encodePacked(r, s, v);
        
        // Should fail when paused
        vm.deal(relayer1, 1 ether);
        vm.prank(relayer1);
        vm.expectRevert("EnforcedPause");
        trustedRelayer.requestEmailVerification{value: 0.001 ether}(emailHash, user1, signature);
        
        // Unpause and try again
        vm.prank(owner);
        trustedRelayer.unpause();
        
        vm.prank(relayer1);
        trustedRelayer.requestEmailVerification{value: 0.001 ether}(emailHash, user1, signature);
        
        (bool verified,,) = trustedRelayer.getVerificationStatus(emailHash);
        assertTrue(verified);
    }
    
    function testSecurityConfigUpdate() public {
        vm.prank(owner);
        trustedRelayer.updateSecurityConfig(2 hours, 100 gwei, 200);
        
        assertEq(trustedRelayer.verificationTimeout(), 2 hours);
        assertEq(trustedRelayer.maxGasPrice(), 100 gwei);
        assertEq(trustedRelayer.dailyRelayLimit(), 200);
    }
    
    function testWithdrawFees() public {
        // Send some ETH to the contract
        vm.deal(address(trustedRelayer), 1 ether);
        
        address payable recipient = payable(address(0x9999));
        uint256 initialBalance = recipient.balance;
        
        vm.prank(owner);
        trustedRelayer.withdrawFees(recipient);
        
        assertEq(recipient.balance, initialBalance + 1 ether);
        assertEq(address(trustedRelayer).balance, 0);
    }
    
    function testUnauthorizedRelayerFails() public {
        address unauthorizedRelayer = address(0x3333);
        string memory email = "unauthorized@example.com";
        bytes32 emailHash = keccak256(abi.encodePacked(email));
        
        uint256 nonce = trustedRelayer.userNonces(user1);
        bytes32 messageHash = keccak256(abi.encodePacked(emailHash, user1, nonce));
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(PRIVATE_KEY_USER1, messageHash);
        bytes memory signature = abi.encodePacked(r, s, v);
        
        vm.deal(unauthorizedRelayer, 1 ether);
        vm.prank(unauthorizedRelayer);
        vm.expectRevert(TrustedRelayer.UnauthorizedRelayer.selector);
        trustedRelayer.requestEmailVerification{value: 0.001 ether}(emailHash, user1, signature);
    }
}