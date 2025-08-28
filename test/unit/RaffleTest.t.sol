// SPDX-License-Identifier: MIT
pragma solidity 0.8.19;

import {Test} from "forge-std/Test.sol";
import {Raffle} from "src/Raffle.sol";
import {HelperConfig} from "script/HelperConfig.s.sol";
import {DeployRaffle} from "script/DeployRaffle.s.sol";
import {Vm} from "forge-std/Vm.sol";
import {VRFCoordinatorV2_5Mock} from "@chainlink/contracts/src/v0.8/vrf/mocks/VRFCoordinatorV2_5Mock.sol";

contract RaffleTest is Test {
    HelperConfig public helperConfig;
    Raffle public raffle;

    event RafFleEntered(address indexed player);
    event PickWinner(address indexed winner);

    address public PLAYER = makeAddr("player");
    uint256 public constant STARTING_PLAYER_BAL = 10 ether;
    uint256 public constant LOCAL_CHAIN_ID = 31337;

    uint256 entranceFee;
    uint256 interval;
    address vrfCoordinator;
    bytes32 gasLane;
    uint256 subscriptionId;
    uint32 callbackGasLimit;

    function setUp() external {
        DeployRaffle deployer = new DeployRaffle();
        (raffle, helperConfig) = deployer.deployContract();

        HelperConfig.NetworkConfig memory config = helperConfig.getConfig();
        entranceFee = config.entranceFee;
        interval = config.interval;
        vrfCoordinator = config.vrfCoordinator;
        gasLane = config.gasLane;
        subscriptionId = config.subscriptionId;
        callbackGasLimit = config.callbackGasLimit;

        vm.deal(PLAYER, STARTING_PLAYER_BAL);
    }

    function testRaffleStateIsOpen() public view {
        assert(raffle.getRaffleState() == Raffle.RaffleState.OPEN);
        // assert(raffle==1);
    }

    function testRaffleEntranceFeeIsEnough() public {
        //Arrange
        vm.prank(PLAYER);
        //Act/Assert
        vm.expectRevert(Raffle.Raffle__NotEnoughEth.selector);
        raffle.enterRaffle();
    }

    function testS_playersIsUpdated() public {
        //Arrange
        vm.prank(PLAYER);

        //Act
        raffle.enterRaffle{value: entranceFee}();

        //Assert
        assert(raffle.getRafflePlayersList(0) == PLAYER);
    }

    function testEmitRaffleEnteringEvent() public {
        vm.prank(PLAYER);

        vm.expectEmit(true, false, false, false, address(raffle)); // we have only one parameter in Event we defined so only first arg is true
        emit RafFleEntered(PLAYER);

        raffle.enterRaffle{value: entranceFee}();

    }

    function testDontAllowPlayersWhenRaffleIsPickingWinner() public {
        //Arrange
        vm.prank(PLAYER);
        raffle.enterRaffle{value: entranceFee}();
        vm.warp(block.timestamp + interval + 1);
        vm.roll(block.number + 1);
        raffle.PerformUpKeep("");

        // Act/Assert
        vm.expectRevert(Raffle.Raffle__RaffleNOTOPEN.selector);
        vm.prank(PLAYER);
        raffle.enterRaffle{value: entranceFee}();
    }

    function testCheckUpKeepReturnsFalseIfNoBal() public {
        
        // vm.prank(PLAYER);
        // raffle.enterRaffle{value: entranceFee}();
        vm.warp(block.timestamp + interval + 1);
        vm.roll(block.number + 1); //this is optional

        vm.expectRevert(Raffle.Raffle__UpKEEPNOPBAL.selector);
    //    (bool upKeepNeeded, ) = 
        raffle.checkUpKeep("");


        // assert(upKeepNeeded == false);
    }
    function testCheckUpKeepReturnsFalseIfIsntOpen() public {
        vm.prank(PLAYER);
        raffle.enterRaffle{value: entranceFee}();
        vm.warp(block.timestamp + interval + 1);
        vm.roll(block.number + 1); // this is just optional
        raffle.PerformUpKeep("");

        (bool upKeepNeeded, ) = raffle.checkUpKeep("");

        assert(upKeepNeeded == false);

    }
    function testCheckUpKeepReturnsFalseIfEnoughTimeHasntPassed() public {
        vm.prank(PLAYER);
        raffle.enterRaffle{value: entranceFee}();
        vm.roll(block.number+1);
        // we didn't updated timestamp so it should return false

        (bool upKeepNeeded, ) = raffle.checkUpKeep("");
        assert(upKeepNeeded == false);
    }
    //  Now checking Perform UpKeep FUnc

    function testPerformUpKeepOnlyRunIfCheckUpKeepTrue() public {
        vm.prank(PLAYER);
        raffle.enterRaffle{value: entranceFee}();
        vm.warp(block.timestamp + interval + 1);
        vm.roll(block.number+1);

        raffle.PerformUpKeep("");
    }

    function testPerformUpKeepRevertsError() public {
        uint256 currBal = 0;
        Raffle.RaffleState state = raffle.getRaffleState();

        vm.prank(PLAYER);
        raffle.enterRaffle{value: entranceFee}();
        currBal += entranceFee; 

        vm.expectRevert(
            abi.encodeWithSelector(Raffle.Raffle__UpKeepNeededError.selector, currBal, 1, state)
        );
        raffle.PerformUpKeep("");
    }
    modifier raffleEntered() {
        vm.prank(PLAYER);
        raffle.enterRaffle{value: entranceFee}();
        vm.warp(block.timestamp + interval + 1);
        vm.roll(block.number+1);
        _;
    }

    function testPerformUpKeepUpdatesRaffleStateAndEmitsReqId() public raffleEntered {
    
        //Act
        vm.recordLogs();
        raffle.PerformUpKeep("");
        Vm.Log[] memory entries = vm.getRecordedLogs();
        bytes32 requestId = entries[1].topics[1];

        //Assert
        Raffle.RaffleState raffleState = raffle.getRaffleState();
        assert(uint256(requestId) > 0);
        assert(uint256(raffleState) == 1);
    } 

    ///////////////// fulfill random words /////////////////

    modifier skipFork() {
        if (block.chainid != LOCAL_CHAIN_ID){
            return;
        }
        _;
    }


    // fuzz testing by passing a parameter in header and setting no. of runs in foundry.toml
    function testFulfillRandomWordsAfterPerformUpKeep(uint256 fuzzWord) public raffleEntered skipFork{

        vm.expectRevert(VRFCoordinatorV2_5Mock.InvalidRequest.selector);
        VRFCoordinatorV2_5Mock(vrfCoordinator).fulfillRandomWords(fuzzWord,address(raffle));
        
    }

    // one Giant Test

    function testContractPicksWinnerResetsAndSendsMoney() public raffleEntered skipFork {

        //Arrange

        address expectedWinner = address(1);

        for (uint256 i = 1; i<4; i++){ // total 4 players 
            address newPlayer = address(uint160(i));
            hoax(newPlayer, 1 ether);
            raffle.enterRaffle{value: entranceFee}();
        }
        uint256 startingTimeStamp = raffle.getLastTimeStamp();
        uint256 winnerStartingBal = expectedWinner.balance;

        //Act
        vm.recordLogs();
        raffle.PerformUpKeep("");
        Vm.Log[] memory entries = vm.getRecordedLogs();
        bytes32 requestId = entries[1].topics[1];
        VRFCoordinatorV2_5Mock(vrfCoordinator).fulfillRandomWords(uint256(requestId), address(raffle));

        //Assert

        uint256 lastTimeStamp = raffle.getLastTimeStamp();
        address recentWinner = raffle.getRecentWinner();
        uint256 winnerBal = recentWinner.balance;
        Raffle.RaffleState state = raffle.getRaffleState();
        uint256 prize = entranceFee * 4;

        assert(lastTimeStamp >= startingTimeStamp);
        assert(recentWinner == expectedWinner);
        assert(uint256(state) == 0);
        assert(winnerBal == winnerStartingBal + prize);
    }
}
