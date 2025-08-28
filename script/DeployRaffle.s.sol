// SPDX-License-Identifier: MIT

pragma solidity 0.8.19;

import {Script} from "forge-std/Script.sol";
import {Raffle} from "src/Raffle.sol";
import {HelperConfig} from "./HelperConfig.s.sol";
import {CreateSubscription, FundSubscription, AddConsumer} from "./Interactions.s.sol";

contract DeployRaffle is Script {
    function run() public {
        deployContract();
    }

    function deployContract() public returns(Raffle, HelperConfig){
        HelperConfig helperConfig = new HelperConfig();

        HelperConfig.NetworkConfig memory config = helperConfig.getConfig();
        
        if(config.subscriptionId == 0){
            CreateSubscription subsContract = new CreateSubscription();
            (config.subscriptionId, config.vrfCoordinator) = subsContract.createSubscription();
        }

        FundSubscription fundSubs = new FundSubscription();
        fundSubs.fundSubscription(config.vrfCoordinator, config.subscriptionId, config.link, config.account);



        vm.startBroadcast(config.account);
        Raffle raffle = new Raffle(
            config.entranceFee,
            config.interval,
            config.vrfCoordinator,
            config.gasLane,
            config.subscriptionId,
            config.callbackGasLimit
        );
        // uint256 raffle = 1;
        vm.stopBroadcast();

        // adding address of contract raffle as consumer
        AddConsumer addConsumer = new AddConsumer();
        addConsumer.addConsumer(address(raffle), config.subscriptionId, config.vrfCoordinator, config.account);

        return (raffle, helperConfig);
    }
}