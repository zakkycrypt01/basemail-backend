// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Script, console} from "forge-std/Script.sol";
import {TrustedRelayer} from "../contracts/TrustedRelayer.sol";
import {BaseMailer} from "../contracts/BaseMailer.sol";

contract DeployTrustedRelayer is Script {
    function run() external {
        uint256 deployerPrivateKey = vm.envUint("PRIVATE_KEY");
        address baseMailerAddress = vm.envAddress("BASE_MAILER_ADDRESS");
        address initialOwner = vm.addr(deployerPrivateKey);
        
        vm.startBroadcast(deployerPrivateKey);

        // Deploy TrustedRelayer
        TrustedRelayer trustedRelayer = new TrustedRelayer(
            baseMailerAddress,
            initialOwner
        );
        
        console.log("TrustedRelayer deployed to:", address(trustedRelayer));
        console.log("BaseMailer address:", baseMailerAddress);
        console.log("Initial owner:", initialOwner);
        
        // Add the relayer as an authorized relayer (with 100 daily limit)
        trustedRelayer.addRelayer(address(trustedRelayer), 100);
        console.log("Self-authorized as relayer with 100 daily limit");
        
        // Set up BaseMailer to authorize this relayer
        BaseMailer baseMailer = BaseMailer(baseMailerAddress);
        
        // Check if the deployer is the owner of BaseMailer
        if (baseMailer.owner() == initialOwner) {
            baseMailer.authorizeRelayer(address(trustedRelayer), true);
            baseMailer.setTrustedRelayer(address(trustedRelayer));
            console.log("Authorized TrustedRelayer in BaseMailer");
        } else {
            console.log("WARNING: Deployer is not BaseMailer owner. Manual authorization required:");
            console.log("- Call BaseMailer.authorizeRelayer(", address(trustedRelayer), ", true)");
            console.log("- Call BaseMailer.setTrustedRelayer(", address(trustedRelayer), ")");
        }

        vm.stopBroadcast();
    }
}