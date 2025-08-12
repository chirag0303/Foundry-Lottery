// SPDX-License-Identifier: MIT

pragma solidity 0.8.19;
import {VRFConsumerBaseV2Plus} from "@chainlink/contracts/src/v0.8/vrf/dev/VRFConsumerBaseV2Plus.sol";
import {VRFV2PlusClient} from "@chainlink/contracts/src/v0.8/vrf/dev/libraries/VRFV2PlusClient.sol";

/**
 * @title A sample Raffle Contract
 * @author Chirag Goyal
 * @notice Sample contract for raffle
 * @dev Implements Chainlink VRF
 */

contract Raffle is VRFConsumerBaseV2Plus {
    error Raffle__NotEnoughEth();
    error Raffle__TxnFailed();
    error Raffle__RaffleNOTOPEN();
    error Raffle__UpKeepNeededError(uint256 balance, uint256 playersLength, uint256 raffleState);
    error Raffle__UpKEEPNOPBAL();

    enum RaffleState {
        OPEN,
        PICKINGWINNER
    }

    uint16 private constant REQUEST_CONFIRMATIONS = 3;
    uint16 private constant NUM_WORDS = 1;
    uint256 private immutable i_entranceFee;
    uint256 private immutable i_interval;
    uint256 private immutable i_subscriptionId;
    bytes32 private immutable i_keyHash;
    uint32 private immutable i_callbackGasLimit;
    address payable[] private s_players;
    uint256 private s_lastTimeStamp;
    address private s_recentWinner;
    RaffleState private s_raffleState;

    event RafFleEntered(address indexed player);
    event PickWinner(address indexed winner);
    event RequestId(uint256 indexed requestId);

    constructor(
        uint256 _entranceFee,
        uint256 _interval,
        address vrfCoordinator,
        bytes32 gasLane,
        uint256 _subscriptionId,
        uint32 _callbackGasLimit
    ) VRFConsumerBaseV2Plus(vrfCoordinator) {
        // beacuse we are inheriting VRFConsumerBaseV2Plus, we need to add that constructor also
        i_entranceFee = _entranceFee;
        i_interval = _interval;
        i_subscriptionId = _subscriptionId;
        i_keyHash = gasLane;
        i_callbackGasLimit = _callbackGasLimit;

        s_lastTimeStamp = block.timestamp;
        s_raffleState = RaffleState.OPEN;
    }

    function enterRaffle() external payable {
        // require(msg.value >= i_entranceFee, "Send more to join Raffle");

        if (msg.value < i_entranceFee) revert Raffle__NotEnoughEth();

        if (s_raffleState != RaffleState.OPEN) {
            revert Raffle__RaffleNOTOPEN();
        }

        s_players.push(payable(msg.sender));
        emit RafFleEntered(msg.sender);
    }

    function checkUpKeep(
        bytes memory /*checkData*/
    ) public view returns (bool upkeepNeeded, bytes memory performData) 
    {
        bool timeHasPassed = (block.timestamp - s_lastTimeStamp) >= i_interval;
        bool raffleState = s_raffleState == RaffleState.OPEN;
        bool checkBalance = address(this).balance > 0;
        bool hasPlayers = s_players.length > 0;
        if (!checkBalance) revert Raffle__UpKEEPNOPBAL();
        upkeepNeeded = timeHasPassed && raffleState && checkBalance && hasPlayers;

        return (upkeepNeeded, "");

    }


    function PerformUpKeep(
        bytes calldata /*checkData*/
        ) external {
        //check to see if enough time has passed

        (bool upkeepNeeded,) = checkUpKeep("");
        if (!upkeepNeeded) {
            revert Raffle__UpKeepNeededError(address(this).balance, s_players.length, uint256(s_raffleState));
        }

        
        if (block.timestamp - s_lastTimeStamp < i_interval) {
            revert();
        }

        s_raffleState = RaffleState.PICKINGWINNER;
        VRFV2PlusClient.RandomWordsRequest memory request = VRFV2PlusClient
            .RandomWordsRequest({
                keyHash: i_keyHash,
                subId: i_subscriptionId,
                requestConfirmations: REQUEST_CONFIRMATIONS,
                callbackGasLimit: i_callbackGasLimit,
                numWords: NUM_WORDS,
                extraArgs: VRFV2PlusClient._argsToBytes(
                    VRFV2PlusClient.ExtraArgsV1({nativePayment: false})
                )
            });

        uint256 requestId  = s_vrfCoordinator.requestRandomWords(request);

        emit RequestId(requestId);
        //we will be getting random number using chainlink VRF
    }

    
    // using random function to pick a winner's index
    function fulfillRandomWords(
        uint256 /*requestId*/,
        uint256[] calldata randomWords
    ) internal override {
        uint256 indexWinner = randomWords[0] % s_players.length;

        address payable recentWinner = s_players[indexWinner];
        s_recentWinner = recentWinner;

        s_raffleState = RaffleState.OPEN; // Raffle is again set to open
        s_players = new address payable[](0); // players array is initialised
        s_lastTimeStamp = block.timestamp; // time gets resetted

        (bool success, ) = recentWinner.call{value: address(this).balance}("");
        if (!success) {
            revert Raffle__TxnFailed();
        }
        emit PickWinner(recentWinner);
    }

    // Getter Functions
    function getEntranceFee() external view returns (uint256) {
        return i_entranceFee;
    }

    function getRaffleState() external view returns (RaffleState){
        return s_raffleState;
    }

    function getRafflePlayersList(uint256 index) external view returns(address){
        return s_players[index];
    }

    function getLastTimeStamp() external view returns (uint256) {
        return s_lastTimeStamp;
    }

    function getRecentWinner() external view returns(address) {
        return s_recentWinner;
    }
}
 