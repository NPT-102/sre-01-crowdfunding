// SPDX-License-Identifier: MIT
pragma solidity 0.8.20;

import "./FundingRecipient.sol";

contract CrowdFund {
    error AlreadyCompleted();
    error CampaignClosed();
    error AlreadyExecuted();
    error NotOpenToWithdraw();
    error TooEarly(uint256 deadline, uint256 currentTimestamp);
    error WithdrawTransferFailed(address to, uint256 amount);

    FundingRecipient public fundingRecipient;
    mapping(address => uint256) public balances;
    uint256 public constant threshold = 1 ether;
    uint256 public deadline = block.timestamp + (block.chainid == 11155111 ? 2 hours : 30 seconds);
    bool public openToWithdraw;
    bool public executed;

    event Contribution(address indexed contributor, uint256 amount);
    event Withdrawal(address indexed contributor, uint256 amount);
    event Finalized(bool funded, uint256 total);

    constructor(address fundingRecipientAddress) {
        fundingRecipient = FundingRecipient(fundingRecipientAddress);
    }

    modifier notCompleted() {
        if (fundingRecipient.completed()) revert AlreadyCompleted();
        _;
    }

    function contribute() public payable notCompleted {
        if (block.timestamp >= deadline || executed) revert CampaignClosed();
        balances[msg.sender] += msg.value;
        emit Contribution(msg.sender, msg.value);
    }

    receive() external payable {
        contribute();
    }

    function timeLeft() public view returns (uint256) {
        return block.timestamp < deadline ? deadline - block.timestamp : 0;
    }

    function execute() public notCompleted {
        if (block.timestamp < deadline) revert TooEarly(deadline, block.timestamp);
        if (executed) revert AlreadyExecuted();
        executed = true;
        uint256 total = address(this).balance;
        openToWithdraw = total < threshold;
        if (!openToWithdraw) fundingRecipient.complete{value: total}();
        emit Finalized(!openToWithdraw, total);
    }

    function withdraw() public notCompleted {
        if (!openToWithdraw) revert NotOpenToWithdraw();
        uint256 amount = balances[msg.sender];
        if (amount == 0) return;
        balances[msg.sender] = 0;
        (bool sent, ) = payable(msg.sender).call{value: amount}("");
        if (!sent) revert WithdrawTransferFailed(msg.sender, amount);
        emit Withdrawal(msg.sender, amount);
    }
}
