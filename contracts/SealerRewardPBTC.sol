// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

/// @title SealerRewardPBTC — pays the block sealer in PseudoBitcoin (pBTC).
/// @notice The PDOGE chain is Clique PoA: blocks are sealed by a rotating
/// set of signers, and the sealer already collects the block's PDOGE gas
/// fees. This contract adds a PseudoBitcoin reward on top, so validating
/// earns the mined coin. The reward comes from a pool of already-mined
/// pBTC (funded by the operator once mining starts); it does not mint new
/// pBTC and does not change how pBTC is mined. This is the pBTC version of
/// SealerReward (which pays pBitcoin); pBitcoin is abandoned.
/// @dev A claim pays the sealer of the CURRENT block only (block.coinbase).
/// The contract cannot see past blocks' sealers, so a block with no claim
/// is skipped — it is not paid retroactively. One payment per block.
interface IERC20 {
    function transfer(address to, uint256 amount) external returns (bool);
    function transferFrom(address from, address to, uint256 amount) external returns (bool);
    function balanceOf(address account) external view returns (uint256);
}

contract SealerRewardPBTC {
    address public immutable pbtc;
    address public owner;
    uint256 public rewardPerBlock;
    uint256 public lastPaidBlock;

    event Claimed(address indexed sealer, uint256 indexed blockNumber, uint256 amount);
    event Funded(address indexed from, uint256 amount);
    event RateChanged(uint256 newRate);
    event OwnershipTransferred(address indexed newOwner);

    constructor(address _pbtc, uint256 _rewardPerBlock) {
        require(_pbtc != address(0), "pbtc is zero");
        pbtc = _pbtc;
        owner = msg.sender;
        rewardPerBlock = _rewardPerBlock;
    }

    /// @notice Pay the sealer of the current block. Anyone may call it;
    /// the payment always goes to block.coinbase (the sealer), never the caller.
    /// Pays once per block; blocks with no claim are skipped.
    function claim() external {
        require(block.number > lastPaidBlock, "already paid this block");
        require(IERC20(pbtc).balanceOf(address(this)) >= rewardPerBlock, "pool empty");
        lastPaidBlock = block.number;
        address sealer = block.coinbase;
        require(IERC20(pbtc).transfer(sealer, rewardPerBlock), "transfer failed");
        emit Claimed(sealer, block.number, rewardPerBlock);
    }

    /// @notice Top up the pool. Caller must approve this contract first.
    function fund(uint256 amount) external {
        require(IERC20(pbtc).transferFrom(msg.sender, address(this), amount), "transfer failed");
        emit Funded(msg.sender, amount);
    }

    /// @notice Change the per-block reward. Owner only.
    function setRate(uint256 _rewardPerBlock) external {
        require(msg.sender == owner, "not owner");
        rewardPerBlock = _rewardPerBlock;
        emit RateChanged(_rewardPerBlock);
    }

    /// @notice Recover PseudoBitcoin from the pool. Owner only.
    function withdraw(uint256 amount) external {
        require(msg.sender == owner, "not owner");
        require(IERC20(pbtc).transfer(owner, amount), "transfer failed");
    }

    /// @notice Hand ownership to a new address. Owner only.
    function transferOwnership(address newOwner) external {
        require(msg.sender == owner, "not owner");
        require(newOwner != address(0), "new owner is zero");
        owner = newOwner;
        emit OwnershipTransferred(newOwner);
    }

    function balance() external view returns (uint256) {
        return IERC20(pbtc).balanceOf(address(this));
    }
}
