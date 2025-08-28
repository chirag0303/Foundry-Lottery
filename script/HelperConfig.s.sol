// SPDX-License-Identifier: MIT
pragma solidity 0.8.19;

import {Script} from "forge-std/Script.sol";
import {VRFCoordinatorV2_5Mock} from "@chainlink/contracts/src/v0.8/vrf/mocks/VRFCoordinatorV2_5Mock.sol";
import {LinkToken} from "../test/mock/LinkToken.sol";


contract HelperConfig is Script{
    error HelperConfig__InvalidChainId();


    uint256 public constant SEPOLIA_CHAIN_ID = 11155111;
    uint256 public constant LOCAL_CHAIN_ID = 31337;


    struct NetworkConfig{
        uint256 entranceFee;
        uint256 interval;
        address vrfCoordinator;
        bytes32 gasLane;
        uint256 subscriptionId;
        uint32 callbackGasLimit;
        address link;
        address account;
    }

    NetworkConfig public networkConfig;

    mapping(uint256 chainId => NetworkConfig) public localNetworkConfigs;
    constructor() {
        localNetworkConfigs[SEPOLIA_CHAIN_ID] = getSepoliaConfig();
    }

    function getConfigByChainId(uint256 chainId) public returns (NetworkConfig memory){
        if(localNetworkConfigs[chainId].vrfCoordinator != address(0)){
            return localNetworkConfigs[chainId];
        } else if (chainId == LOCAL_CHAIN_ID){
            return anvilNetworkConfig();
        } else{
            revert HelperConfig__InvalidChainId();
        }
    }

    function getConfig() public returns(NetworkConfig memory) {
        return getConfigByChainId(block.chainid);
    }

    function getSepoliaConfig() public pure returns(NetworkConfig memory) {
        return NetworkConfig({
            entranceFee: 0.01 ether, // 1e16 wei
            interval: 30, //30 seconds
            vrfCoordinator: 0x9DdfaCa8183c41ad55329BdeeD9F6A8d53168B1B,
            gasLane: 0x787d74caea10b2b357790d5b5247c2f63d1d91572a9846f780606e4d953677ae,
            callbackGasLimit: 500000,
            subscriptionId: 0,
            link: 0x779877A7B0D9E8603169DdbD7836e478b4624789,
            account: 0x36b4339F5d2596D7622CD6FAAF183D9178aa1c2d
        }); 
    }

    function anvilNetworkConfig() public returns(NetworkConfig memory){
        if(networkConfig.vrfCoordinator != address(0)){
            return networkConfig;
        }

        vm.startBroadcast();
        VRFCoordinatorV2_5Mock vrfCoordinatorMock = new VRFCoordinatorV2_5Mock(0.25 ether , 1e9, 4e15);
        LinkToken linkAdd = new LinkToken();
        uint256 subscriptionId = vrfCoordinatorMock.createSubscription();
        vm.stopBroadcast();

        networkConfig = NetworkConfig({
            entranceFee: 0.01 ether, // 1e16 wei
            interval: 30, //30 seconds
            vrfCoordinator: address(vrfCoordinatorMock),
            gasLane: 0x787d74caea10b2b357790d5b5247c2f63d1d91572a9846f780606e4d953677ae, //doesn't matter 
            callbackGasLimit: 500000, //doesn't matter Mock contract
            subscriptionId: subscriptionId,
            link: address(linkAdd),
            account: 0x1804c8AB1F12E6bbf3894d4083f33e07309d1f38
        });
        return networkConfig;
    }
}