// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Script, console} from "forge-std/Script.sol";
import {BaseMailer} from "../contracts/BaseMailer.sol";

contract Deploy is Script {
    function run() external {
        uint256 deployerPrivateKey = vm.envUint("PRIVATE_KEY");
        address trustedRelayer = vm.envAddress("TRUSTED_RELAYER");
        
        vm.startBroadcast(deployerPrivateKey);

        // Deploy BaseMailer
        BaseMailer mailer = new BaseMailer(trustedRelayer);
        
        console.log("BaseMailer deployed to:", address(mailer));
        console.log("Trusted relayer set to:", trustedRelayer);
        console.log("Owner:", mailer.owner());

        vm.stopBroadcast();
    }
}