//SPDX-License-Identifier: MIT

pragma solidity ^0.8.18;

import {ConfirmedOwner} from "@chainlink/contracts/src/v0.8/shared/access/ConfirmedOwner.sol";
import {VRFConsumerBaseV2} from "@chainlink/contracts/src/v0.8/vrf/VRFConsumerBaseV2.sol";
import {VRFCoordinatorV2Interface} from "@chainlink/contracts/src/v0.8/vrf/interfaces/VRFCoordinatorV2Interface.sol";

contract Raffle is VRFConsumerBaseV2, ConfirmedOwner {
    error Raffle__NotEnoughEthSent();
    error Raffle__TimeStillNotPassed();
    error Raffle__TranserFailed();
    error Raffle__RaffleNotOpen();
    error Raffle__UpkeepNotNeeded(uint currentBalance, uint numPlayers, uint raffleState);

    uint16 private constant REQUEST_COMFIRMATION = 2;
    uint32 private constant NUM_WORDS = 1;
    bool private constant ENABLE_NATIVE_PAYMENTS = true;

    uint private immutable I_ENTERANCE_FEE;
    uint private immutable I_INTERVAL;
    uint64 private immutable I_SUBSCRIPTION_ID;
    bytes32 private immutable I_GAS_LANE;
    uint32 private immutable I_CALLBACK_GAS_LIMIT;
    VRFCoordinatorV2Interface  private immutable I_COORDINATOR;

    uint private sLastTimeStamp;
    address private sRecentWinner;
    RaffleState sRaffleState = RaffleState.Open;

    address public sOwner;

    event EnteredRaffle(address indexed player);
    event PickedWinner(address indexed winner);
    event RaffleWinner(uint indexed id);

    address payable[] private sPlayers;

    enum RaffleState { Open, Calculating }

    constructor(
        uint96 entranceFee,
        uint interval,
        uint64 subscriptionId,
        bytes32 gasLane,
        uint32 callbackGasLimit,
        address vrfCoordinator
    ) VRFConsumerBaseV2(vrfCoordinator) ConfirmedOwner(msg.sender) {
        I_ENTERANCE_FEE = entranceFee;
        I_INTERVAL = interval;
        I_SUBSCRIPTION_ID = subscriptionId;
        I_GAS_LANE = gasLane;
        I_CALLBACK_GAS_LIMIT = callbackGasLimit;
        sLastTimeStamp = block.timestamp;
        I_COORDINATOR = VRFCoordinatorV2Interface(vrfCoordinator);
        sOwner = msg.sender;
    }

    function enterRaffle() public payable {
        if (msg.value < I_ENTERANCE_FEE) {
            revert Raffle__NotEnoughEthSent();
        }

        if(sRaffleState != RaffleState.Open){
            revert Raffle__RaffleNotOpen();
        }

        sPlayers.push(payable(msg.sender));
        emit EnteredRaffle(msg.sender);
    }

    function checkUpkeep(bytes memory /* checkData */) public view returns(bool, bytes memory){
        (bool timeHasPassed) =  (block.timestamp - sLastTimeStamp) >= I_INTERVAL;
        (bool hasOpen) = RaffleState.Open == sRaffleState;
        (bool hasBalance) = address(this).balance > 0;
        (bool hasPlayers) = sPlayers.length > 0;
        bool upKeepNeeded = (timeHasPassed && hasOpen && hasBalance && hasPlayers);
        return (upKeepNeeded, "0x0");
    }

    function performUpkeep( bytes calldata /* performData */) public {
        (bool upKeepNeeded, ) = checkUpkeep("");
        if(!upKeepNeeded){
            revert Raffle__UpkeepNotNeeded(
                address(this).balance,
                sPlayers.length,
                uint(sRaffleState)
            );
        }

        
        sRaffleState = RaffleState.Calculating;

        uint requestId = I_COORDINATOR.requestRandomWords(
            I_GAS_LANE, I_SUBSCRIPTION_ID, REQUEST_COMFIRMATION, I_CALLBACK_GAS_LIMIT, NUM_WORDS
        );

        emit RaffleWinner(requestId);
    }

    function fulfillRandomWords(uint256 requestId, uint256[] memory randomWords) internal override {

        uint indexOfWinner = randomWords[0] % sPlayers.length;
        address payable winner = sPlayers[indexOfWinner];
        sRecentWinner = winner;

        sRaffleState = RaffleState.Open;
        sPlayers = new address payable[](0);
        sLastTimeStamp = block.timestamp;


        (bool success, ) = winner.call{value: address(this).balance}("");
        if(!success){
            revert Raffle__TranserFailed();
        }

        emit PickedWinner(winner);
    }

    function getEntrenceFee() public view returns (uint) {
        return I_ENTERANCE_FEE;
    }

    function getRaffleState() public view returns(RaffleState){
        return sRaffleState;
    }

    function getPlayers(uint indexOfPlayer) external view returns(address){
        return sPlayers[indexOfPlayer];
    }

    function getPlayersLength() external view returns(uint){
        return sPlayers.length;
    }

    function getLastWinner() external view returns(address){
        return sRecentWinner;
    }

    function getLastTimeStamp() external view returns(uint) {
        return sLastTimeStamp;
    }
}
