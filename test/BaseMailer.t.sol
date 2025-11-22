// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Test} from "forge-std/Test.sol";
import {BaseMailer} from "../contracts/BaseMailer.sol";

contract BaseMailerTest is Test {
    BaseMailer public mailer;
    address public trustedRelayer = address(0x1234);
    address public user1 = address(0x5678);
    address public user2 = address(0x9ABC);

    function setUp() public {
        mailer = new BaseMailer(trustedRelayer);
    }

    function testDeployment() public view {
        assertEq(mailer.owner(), address(this));
        assertEq(mailer.trustedRelayer(), trustedRelayer);
        assertTrue(mailer.authorizedRelayers(address(this)));
        assertTrue(mailer.authorizedRelayers(trustedRelayer));
    }

    function testEmailRegistration() public {
        string memory email = "test@example.com";
        
        vm.prank(user1);
        mailer.registerEmail(email);
        
        assertEq(mailer.emailOwner(email), user1);
        assertEq(mailer.getEmailOwner(email), user1);
        assertTrue(mailer.isEmailRegistered(email));
    }

    function testComputeWalletAddress() public view {
        string memory email = "test@example.com";
        bytes32 emailHash = keccak256(abi.encodePacked(email));
        
        address computed1 = mailer.computeWalletAddress(email);
        address computed2 = mailer.getWalletAddress(emailHash);
        
        assertEq(computed1, computed2);
    }

    function testSendETHToEmail() public {
        string memory email = "recipient@example.com";
        bytes32 emailHash = keccak256(abi.encodePacked(email));
        uint256 amount = 1 ether;
        
        // Give sender some ETH
        vm.deal(user1, 10 ether);
        
        vm.prank(user1);
        mailer.sendCryptoToEmail{value: amount}(
            email,
            address(0), // ETH
            amount,
            false // not NFT
        );
        
        // Check that the deterministic wallet received the ETH
        address walletAddress = mailer.getWalletAddress(emailHash);
        assertEq(walletAddress.balance, amount);
        
        // Check pending transfers
        BaseMailer.CryptoTransfer[] memory transfers = mailer.getPendingTransfers(email);
        assertEq(transfers.length, 1);
        assertEq(transfers[0].amount, amount);
        assertEq(transfers[0].sender, user1);
        assertFalse(transfers[0].claimed);
    }

    function testMailIndexing() public {
        bytes32 cid = keccak256("test-mail-content");
        string memory recipient = "recipient@example.com";
        
        vm.prank(user1);
        mailer.indexMail(cid, recipient, false, true);
        
        uint256[] memory inbox = mailer.getInbox(recipient);
        assertEq(inbox.length, 1);
        
        BaseMailer.Mail memory mail = mailer.getMail(inbox[0]);
        assertEq(mail.cid, cid);
        assertEq(mail.sender, user1);
        assertEq(mail.recipientEmail, recipient);
        assertTrue(mail.hasCrypto);
        assertFalse(mail.isExternal);
    }
}