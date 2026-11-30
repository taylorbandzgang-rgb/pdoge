// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

/// @title PseudoBitcoin — a mineable token that REPLACES pBitcoin.
/// @notice This is the validator-only successor to pBitcoin
///  (0x9575766161412b548300c231D883224F85d60DbD, now abandoned).
///  Economics mirror pBitcoin exactly (EIP-918 / 0xBitcoin pattern):
///  - Name "PseudoBitcoin", symbol "pBTC" (an abbreviation, NOT the BTC
///    ticker — this is not real Bitcoin and must never be passed off as such).
///  - Decimals 8, like Bitcoin / 0xBTC.
///  - Max supply 21,000,000 tokens (21,000,000 * 10^8 base units). Minting
///    stops dead at the cap.
///  - Mining: public mint(nonce, challengeDigest). The digest must equal
///    keccak256(challengeNumber, msg.sender, nonce) and be below miningTarget.
///    A successful mint pays the current reward to the miner, sets a fresh
///    challengeNumber, and adjusts the target toward a 10-minute block time.
///  - Reward rule: initial reward 50 tokens. The reward halves each time the
///    cumulative minted supply crosses a halving threshold. Thresholds are at
///    10,500,000, then 15,750,000, then 18,375,000 tokens minted, and so on.
///    Once the reward would round to 0 base units (era 33), minting is over
///    and mint() reverts.
///  - Cap rule: a mint that would push tokensMinted past MAX_SUPPLY reverts.
///  - No owner, no premine, no ICO, no owner-only mint, no pause, no admin.
///    The deployer gets nothing special; supply is zero at deploy and every
///    token must be mined.
///  - THE ONLY DIFFERENCE FROM pBitcoin: mint() requires the caller to be a
///    current Clique validator. The check goes through the forked geth
///    precompile at 0x100 (isSigner, raw form: 20-byte address in, 1 byte
///    0x01/0x00 out). A non-validator's mint reverts, even with a valid
///    proof-of-work digest. On stock geth (no 0x100 precompile) the call
///    returns empty bytes, so mint() reverts for everyone — the token only
///    works on the forked chain.
///  - The PDOGE chain itself is Clique PoA, so this is NOT consensus
///    proof-of-work. Mining here is proof-of-work inside the token contract:
///    validators burn CPU searching for a nonce whose digest is below target.
///  - Paris EVM only (no PUSH0): the PDOGE chain is pre-Shanghai geth 1.13.
///    Self-contained ERC20 (no OpenZeppelin import) so the bytecode stays
///    free of Cancun-only opcodes. Demo-grade: not audited.
contract PseudoBitcoin {
    /// @notice Max supply in base units: 21,000,000 tokens * 10^8.
    uint256 public constant MAX_SUPPLY = 2_100_000_000_000_000;

    /// @notice First-era mining reward in base units: 50 tokens * 10^8.
    uint256 public constant INITIAL_REWARD = 5_000_000_000;

    /// @notice Target time between successful mints, in seconds (10 minutes).
    uint256 public constant TARGET_BLOCK_TIME = 600;

    /// @notice Starting mining target. Difficulty = 2**256 / target, so the
    ///  initial target 2**240 means ~65,536 hashes expected per mint.
    uint256 public constant INITIAL_TARGET = 1 << 240;

    /// @notice Clique signer precompile (forked geth). Raw isSigner form:
    ///  20-byte address in, 1 byte out (0x01 = signer, 0x00 = not).
    address public constant VALIDATOR_PRECOMPILE = address(0x100);

    /// @notice Current PoW challenge. Changes on every successful mint.
    bytes32 public challengeNumber;

    /// @notice Current mining target: a mint digest must be below this.
    uint256 public miningTarget;

    /// @notice Total base units minted so far (also == totalSupply, since
    ///  tokens only ever enter circulation via mint()).
    uint256 public tokensMinted;

    /// @notice Timestamp of the last successful mint (difficulty adjustment).
    uint256 public lastMintTime;

    /// @notice Emitted on every successful mint.
    event Mint(
        address indexed miner,
        uint256 reward,
        bytes32 indexed challengeNumber,
        uint256 miningTarget
    );

    // --- Minimal self-contained ERC20 (no external dependency) ---
    string public name = "PseudoBitcoin";
    string public symbol = "pBTC";
    uint8 public decimals = 8;
    uint256 public totalSupply;
    mapping(address => uint256) public balanceOf;
    mapping(address => mapping(address => uint256)) public allowance;

    event Transfer(address indexed from, address indexed to, uint256 amount);
    event Approval(address indexed owner, address indexed spender, uint256 amount);

    constructor() {
        challengeNumber = block.number > 0
            ? blockhash(block.number - 1)
            : keccak256(abi.encodePacked(block.timestamp, address(this)));
        miningTarget = INITIAL_TARGET;
        lastMintTime = block.timestamp;
    }

    function transfer(address to, uint256 amount) external returns (bool) {
        _transfer(msg.sender, to, amount);
        return true;
    }

    function approve(address spender, uint256 amount) external returns (bool) {
        allowance[msg.sender][spender] = amount;
        emit Approval(msg.sender, spender, amount);
        return true;
    }

    function transferFrom(address from, address to, uint256 amount) external returns (bool) {
        require(allowance[from][msg.sender] >= amount, "PseudoBitcoin: allowance exceeded");
        allowance[from][msg.sender] -= amount;
        _transfer(from, to, amount);
        return true;
    }

    function _transfer(address from, address to, uint256 amount) internal {
        require(to != address(0), "PseudoBitcoin: transfer to zero address");
        require(balanceOf[from] >= amount, "PseudoBitcoin: insufficient balance");
        balanceOf[from] -= amount;
        balanceOf[to] += amount;
        emit Transfer(from, to, amount);
    }

    function _mint(address to, uint256 amount) internal {
        require(to != address(0), "PseudoBitcoin: mint to zero address");
        totalSupply += amount;
        balanceOf[to] += amount;
        emit Transfer(address(0), to, amount);
    }

    /// @notice Max supply in base units.
    function maxSupply() public pure returns (uint256) {
        return MAX_SUPPLY;
    }

    /// @notice Current PoW challenge.
    function getChallengeNumber() public view returns (bytes32) {
        return challengeNumber;
    }

    /// @notice Current mining target.
    function getMiningTarget() public view returns (uint256) {
        return miningTarget;
    }

    /// @notice Current mining difficulty = 2**256 / miningTarget, i.e. the
    ///  expected number of hashes to find a valid solution.
    function getMiningDifficulty() public view returns (uint256) {
        return type(uint256).max / miningTarget;
    }

    /// @notice Reward (base units) the next successful mint will pay.
    function getMiningReward() public view returns (uint256) {
        return _rewardFor(tokensMinted);
    }

    /// @notice Halving era for a given cumulative minted amount (base units).
    ///  Era 0 while minted < 10,500,000 tokens, era 1 while < 15,750,000,
    ///  era 2 while < 18,375,000, and so on.
    function eraFor(uint256 minted) public pure returns (uint256) {
        return _eraFor(minted);
    }

    /// @notice Reward (base units) that would be paid when cumulative minted
    ///  supply is `minted`. Pure, so the cap/era math can be checked without
    ///  mining out the whole supply.
    function rewardFor(uint256 minted) public pure returns (uint256) {
        return _rewardFor(minted);
    }

    function _eraFor(uint256 minted) internal pure returns (uint256) {
        uint256 era = 0;
        uint256 threshold = MAX_SUPPLY / 2; // 10,500,000 tokens
        while (minted >= threshold) {
            era += 1;
            uint256 increment = MAX_SUPPLY >> (era + 1);
            if (increment == 0) break;
            threshold += increment;
            if (era >= 63) break;
        }
        return era;
    }

    function _rewardFor(uint256 minted) internal pure returns (uint256) {
        uint256 era = _eraFor(minted);
        // INITIAL_REWARD is 5e9 base units; >> 33 is 0, so mining ends at era 33.
        if (era >= 33) return 0;
        return INITIAL_REWARD >> era;
    }

    /// @notice Is `who` a current Clique validator? Reads the forked geth
    ///  precompile at 0x100, raw form: 20-byte address in, 1 byte out
    ///  (0x01 = signer, 0x00 = not). On stock geth the precompile does not
    ///  exist, the call returns empty bytes, and this returns false.
    function isValidator(address who) public view returns (bool) {
        (bool ok, bytes memory ret) = VALIDATOR_PRECOMPILE.staticcall(abi.encodePacked(who));
        return ok && ret.length == 1 && ret[0] == 0x01;
    }

    /// @notice The current Clique validator set, via the 0x100 precompile
    ///  (raw form: empty in, ABI-encoded address[] out). Empty on stock geth.
    function signers() public view returns (address[] memory) {
        (bool ok, bytes memory ret) = VALIDATOR_PRECOMPILE.staticcall("");
        require(ok, "PseudoBitcoin: precompile call failed");
        return abi.decode(ret, (address[]));
    }

    /// @notice Mine PseudoBitcoin. The caller MUST be a current Clique validator
    ///  (checked first, via the 0x100 precompile) — a non-validator reverts
    ///  even with a valid proof-of-work digest. Then, as in pBitcoin: submit
    ///  a nonce whose digest keccak256(challengeNumber, msg.sender, nonce)
    ///  is below miningTarget. Pays the current reward to msg.sender.
    ///  Reverts on a non-validator caller, a stale/wrong digest, a digest
    ///  above target, when the reward has rounded to zero, or if the mint
    ///  would exceed MAX_SUPPLY.
    function mint(uint256 nonce, bytes32 challengeDigest) external returns (bool) {
        require(isValidator(msg.sender), "PseudoBitcoin: caller is not a validator");

        bytes32 digest = keccak256(abi.encodePacked(challengeNumber, msg.sender, nonce));
        require(digest == challengeDigest, "PseudoBitcoin: digest mismatch");
        require(uint256(digest) < miningTarget, "PseudoBitcoin: digest above target");

        uint256 reward = _rewardFor(tokensMinted);
        require(reward > 0, "PseudoBitcoin: mining over");
        require(tokensMinted + reward <= MAX_SUPPLY, "PseudoBitcoin: cap exceeded");

        tokensMinted += reward;
        _mint(msg.sender, reward);

        // Fresh challenge for the next mint. Mixed from the previous block
        // hash AND this mint's miner/nonce, so the challenge changes on
        // every mint — even two mints in the same block — and a spent
        // nonce/challenge can never be replayed.
        challengeNumber = keccak256(
            abi.encodePacked(blockhash(block.number - 1), msg.sender, nonce)
        );

        // Difficulty adjustment toward the 10-minute target block time.
        // newTarget = target * elapsed / 600, clamped to a 2x move per mint
        // so one fast (or slow) mint cannot swing difficulty wildly. Fast
        // mints (< 600s) shrink the target (harder); slow mints grow it.
        // Elapsed is capped at 2x the target block time before the
        // multiplication: any elapsed >= 1200s would clamp to target*2
        // anyway, and the cap keeps miningTarget * elapsed from
        // overflowing uint256 after a long gap between mints. (Without
        // it, a gap over ~9 hours bricked the contract: the overflow
        // reverted the whole mint, rolling back the lastMintTime update,
        // so elapsed could only grow and no mint could ever succeed.)
        uint256 elapsed = block.timestamp - lastMintTime;
        lastMintTime = block.timestamp;
        if (elapsed > 0) {
            if (elapsed > 2 * TARGET_BLOCK_TIME) {
                elapsed = 2 * TARGET_BLOCK_TIME;
            }
            uint256 newTarget = (miningTarget * elapsed) / TARGET_BLOCK_TIME;
            uint256 minTarget = miningTarget / 2;
            uint256 maxTarget = miningTarget * 2;
            if (newTarget < minTarget) newTarget = minTarget;
            if (newTarget > maxTarget) newTarget = maxTarget;
            if (newTarget == 0) newTarget = 1;
            miningTarget = newTarget;
        }

        emit Mint(msg.sender, reward, challengeNumber, miningTarget);
        return true;
    }
}
