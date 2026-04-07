//SPDX-License-Identifier: MIT

pragma solidity ^0.8.18;

import {Script, console} from "forge-std/Script.sol";
import {HelperConfig} from "./HelperConfig.s.sol";
import {VRFCoordinatorV2Mock} from "@chainlink/contracts/src/v0.8/vrf/mocks/VRFCoordinatorV2Mock.sol";
import {LinkToken} from "../test/mocks/LinkToken.sol";
import {DevOpsTools} from "lib/foundry-devops/src/DevOpsTools.sol";

contract CreateSubscription is Script{

    function run() external returns(uint64){
        return createSubscriptionUsingConfig();
    }

    function createSubscriptionUsingConfig() public returns(uint64){
        HelperConfig helperConfig = new HelperConfig();
        (, , , , , address vrfCoordinator, , uint deployKey) = helperConfig.activeNetworkConfig();
        
        return createSubscription(vrfCoordinator, deployKey);
    }

    function createSubscription(address vrfCoordinator, uint deployKey) public returns(uint64){
        vm.startBroadcast(deployKey);
        uint64 subId = VRFCoordinatorV2Mock(vrfCoordinator).createSubscription();
        console.log("Subscription ID:", subId);
        vm.stopBroadcast();
        
        return(subId);
    }
}

contract FundSubscription is Script {
    uint96 public constant FUND_AMOUNT = 3 ether;

    function run() external {
        fundSubscriptionUsingConfig();
    }

    function fundSubscriptionUsingConfig() public {
        HelperConfig helperConfig = new HelperConfig();
        (
            ,
            , 
            uint64 subId,
            , 
            , 
            address vrfCoordinator, 
            address link ,
            uint deployKey
        ) = helperConfig.activeNetworkConfig();

        fundSubscription(subId, vrfCoordinator, link, deployKey);
    }

    function fundSubscription(uint64 subId, address vrfCoordinator, address link, uint deployKey) public {
        console.log("chainId", block.chainid);
        if(block.chainid == 31337){
            vm.startBroadcast(deployKey);
            VRFCoordinatorV2Mock(vrfCoordinator).fundSubscription(subId, FUND_AMOUNT);
            vm.stopBroadcast();
        } else{
            vm.startBroadcast(deployKey);
            LinkToken(link).transferAndCall(vrfCoordinator, FUND_AMOUNT, abi.encode(subId));
            vm.stopBroadcast();
        }
    }
}

contract AddConsumer is Script {

    function run() external {
        address raffle = DevOpsTools.get_most_recent_deployment(
            "Raffle",
            block.chainid
        );

        addConsumerUsingConfig(raffle);
    }

    function addConsumerUsingConfig(address raffle) public {
        HelperConfig helperConfig = new HelperConfig();

        (, , uint64 subId, , , address vrfCoordinator, , uint deployKey) = helperConfig.activeNetworkConfig();

        addConsumer(raffle, subId, vrfCoordinator, deployKey);
    }

    function addConsumer(address raffle, uint64 subId, address vrfCoordinator, uint deployKey) public {
        vm.startBroadcast(deployKey);
        console.log(deployKey);
        console.log("dender: ", msg.sender);
        VRFCoordinatorV2Mock(vrfCoordinator).addConsumer(subId, raffle);
        vm.stopBroadcast();
    }
}
