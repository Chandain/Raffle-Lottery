//SPDX-License-Identifier: MIT

pragma solidity ^0.8.18;


import {Script} from "forge-std/Script.sol";
import {Raffle} from "../src/Raffle.sol";
import {HelperConfig} from "./HelperConfig.s.sol";
import {CreateSubscription, FundSubscription, AddConsumer} from "./Interaction.s.sol";


contract DeployRaffle is Script{
    function run() external returns(Raffle, HelperConfig){
        HelperConfig config = new HelperConfig();

        (
            uint96 entranceFee,
            uint interval,
            uint64 subscriptionId,
            bytes32 gasLane,
            uint32 callbackGasLimit,
            address vrfCoordinator,
            address link,
            uint deployKey
        ) = config.activeNetworkConfig();

        if (subscriptionId == 0){
            CreateSubscription createSubscription = new CreateSubscription();
            subscriptionId = createSubscription.createSubscription(vrfCoordinator, deployKey);

            FundSubscription fundSubscription = new FundSubscription();
            fundSubscription.fundSubscription(subscriptionId, vrfCoordinator, link, deployKey);
        }

        vm.startBroadcast();

        Raffle raffle = new Raffle(
            entranceFee,
            interval,
            subscriptionId,
            gasLane,
            callbackGasLimit,
            vrfCoordinator
        );

        vm.stopBroadcast();

        AddConsumer addConsumer = new AddConsumer();
        addConsumer.addConsumer(address(raffle), subscriptionId, vrfCoordinator, deployKey);

        return (raffle, config);
    }
}