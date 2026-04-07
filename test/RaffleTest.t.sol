//SPDX-License-Identifier: MIT

pragma solidity ^0.8.18;

import {DeployRaffle} from "../script/DeployRaffle.s.sol";
import {Test, console} from "forge-std/Test.sol";
import {Raffle} from "../src/Raffle.sol";
import {HelperConfig} from "../script/HelperConfig.s.sol";
import {Vm} from "forge-std/Vm.sol";
import {VRFCoordinatorV2Mock} from "@chainlink/contracts/src/v0.8/vrf/mocks/VRFCoordinatorV2Mock.sol";

contract RaffleTest is Test{

    event EnteredRaffle(address indexed player);

    Raffle raffle;
    HelperConfig helperConfig;

    address public immutable PLAYER = makeAddr("player");
    uint public constant USER_BALANCE = 10 ether;

    uint entranceFee;
    uint interval;
    uint subscriptionId;
    bytes32 gasLane;
    uint32 callbackGasLimit;
    address vrfCoordinator;
    address link;

    function setUp() public{
        DeployRaffle deployRaffle = new DeployRaffle();

        console.log(msg.sender);
        (raffle, helperConfig) = deployRaffle.run();
        (
            entranceFee,
            interval,
            subscriptionId,
            gasLane,
            callbackGasLimit,
            vrfCoordinator,
            link,
        ) = helperConfig.activeNetworkConfig();

        vm.deal(PLAYER, USER_BALANCE);
    }

    function testRaffleInitializesInOpenState() public view{
        assert(raffle.getRaffleState() == Raffle.RaffleState.Open);
    }

    function testRaffleRevertsWhenYouDontPayEnough() public {
        
        vm.prank(PLAYER);

        vm.expectRevert(Raffle.Raffle__NotEnoughEthSent.selector);
        raffle.enterRaffle();
    }

    function testRaffleRecordsPlayerWhenTheyEnter() public {
        vm.prank(PLAYER);

        raffle.enterRaffle{value: entranceFee}();
        address player = raffle.getPlayers(0);

        assert(player == PLAYER);
    }

    function testEmitsEventOnEntrance() public {
        vm.prank(PLAYER);

        vm.expectEmit(true, false, false, false, address(raffle));
        
        emit EnteredRaffle(PLAYER);

        raffle.enterRaffle{value: entranceFee}();

    }

    function testCantEnterWhenRaffleCalculate() public {
        vm.prank(PLAYER);
        
        raffle.enterRaffle{value: entranceFee}();
        vm.warp(block.timestamp + interval + 1);
        vm.roll(block.number + 1);
        raffle.performUpkeep("");

        vm.expectRevert(Raffle.Raffle__RaffleNotOpen.selector);

        raffle.enterRaffle{value: entranceFee}();
    }

    function testCheckupKeepReturnsFalseIfItHasNoBalance() public {
        vm.warp(block.timestamp + interval + 1);
        vm.roll(block.number + 1);

        (bool upKeepNeeded, ) = raffle.checkUpkeep("");

        assert(!upKeepNeeded);
    }

    function testCheckUpkeepNeededRetursFalseIfItNotOpen() public {
        vm.prank(PLAYER);
        
        raffle.enterRaffle{value: entranceFee}();
        vm.warp(block.timestamp + interval + 1);
        vm.roll(block.number + 1);
        raffle.performUpkeep("");

        (bool upKeepNeeded, ) = raffle.checkUpkeep(""); 
        assert(upKeepNeeded == false);
    }

    function testCheckUpkeepIfTimeHasntPassed() public view {
        (bool upKeepNeeded, ) = raffle.checkUpkeep("");

        assert(!upKeepNeeded);
    }

    function testCheckUpkeepReturnTrueIfAllParameterAreGood() public {
        vm.prank(PLAYER);

        raffle.enterRaffle{value: entranceFee}();

        vm.warp(block.timestamp + interval + 1);
        vm.roll(block.number + 1);

        (bool upKeepNeeded, ) = raffle.checkUpkeep("");
        assert(upKeepNeeded == true);
    }

    modifier enterAndWarp(){
        vm.prank(PLAYER);

        raffle.enterRaffle{value: entranceFee}();

        vm.warp(block.timestamp + interval + 1);
        vm.roll(block.number + 1);
        _;
    }

    function testPerformUpkeepCanOnlyRunIfCheckUpTrue() public enterAndWarp {
        raffle.performUpkeep("");
    }

    function testPerformUpkeepRevertsIfRunIfCheckUpFalse() public {
        uint256 curBalance = 0;
        uint256 numPlayer = 0;
        uint256 curState = 0;

        vm.expectRevert(abi.encodeWithSelector(Raffle.Raffle__UpkeepNotNeeded.selector, curBalance, numPlayer, curState));

        raffle.performUpkeep("");
    }

    function testPerformUpkeepUpdatesRaffleStateAndEmitRequestId() public enterAndWarp{
        vm.recordLogs();

        raffle.performUpkeep("");
        Vm.Log[] memory entries = vm.getRecordedLogs();
        bytes32 requestId = entries[1].topics[1];

        Raffle.RaffleState rState = raffle.getRaffleState();

        assert(uint(requestId) > 0);
        assert(uint256(rState) == 1);
    }

    function testFullfillRandomWordsCanOnlyBeCalledAfterPerformUpkeep(uint randomId) public enterAndWarp {

        vm.expectRevert("nonexistent request");
        VRFCoordinatorV2Mock(vrfCoordinator).fulfillRandomWords(
            randomId,
            address(raffle)
        );
    }   

    function testFulfillRandomWordsPicksAWinnerandResetsAndSendMoney() public enterAndWarp {
        
        uint startingIndex = 1;
        uint amountPlayer = 5;

        for(uint x = startingIndex; x < amountPlayer + 1; x++){
            address player = address(uint160(x));
            hoax(player, USER_BALANCE);

            raffle.enterRaffle{value: entranceFee}();
        }

        uint prize = entranceFee * (amountPlayer + 1);

        // uint previousTime = raffle.getLastTimeStamp();

        vm.recordLogs();
        raffle.performUpkeep("");
        Vm.Log[] memory entries = vm.getRecordedLogs();
        bytes32 requestId = entries[1].topics[1];

        VRFCoordinatorV2Mock(vrfCoordinator).fulfillRandomWords(uint(requestId), address(raffle));

        assert(raffle.getLastWinner().balance == USER_BALANCE + prize - entranceFee);
    }                   
}