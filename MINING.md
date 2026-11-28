# pBitcoin Mining — State of the Chain

pBitcoin is a mineable token that lives **only** on the PDOGE chain (chain ID **42069**). Fair launch, zero premine, fixed 21M cap, Bitcoin-style halvings. Mining is proof-of-work inside the token contract — anyone can mine.

> **Numbers below are live as of 2026-11-28.** They change with every mint. Refresh them anytime with `PBITCOIN_ADDRESS=0x9575766161412b548300c231D883224F85d60DbD node scripts/pbitcoin-status.js` (read-only, no key needed) — it prints the same table from the chain itself.
>
> **Chain wiped 2026-11-28:** the VM ran out of memory and geth recovered only to the Nov 13 state (block 281), starting a new history. Mining restarted from there. The Nov 15 numbers (9,050 minted, 181 mints) are from the old history and are gone. Supply was 4,500 as of Nov 28 — run the status script for the live number.
>
> **Redeployed 2026-11-12:** the original contract was lost when the old anvil chain was wiped. This is the current contract on the multi-node geth chain (chain 42069). The old address `0x2D3D8Be994ee04531Bfcef9234Be26E793DF5C37` is dead — do not use it.

## Live status

| | |
|---|---|
| **Contract** | `0x9575766161412b548300c231D883224F85d60DbD` |
| **Name / symbol** | pBitcoin / ₿ (the Bitcoin glyph — this is *not* real Bitcoin, and the BTC ticker is deliberately not used) |
| **Decimals** | 8 |
| **Minted so far** | **4,500 / 21,000,000** (as of Nov 28, 2026 — run the status script for the live number) |
| **Reward era** | **0 — 50 pBitcoin per mint** (halves at 10,500,000 minted, then 15,750,000, then 18,375,000…) |

Successful mints, difficulty, and the next-mint estimate change constantly — run the status script above for the live numbers.

About that estimate: nobody knows the network hashrate, so there is no single "time to next mint." The expected work is the difficulty, and the time is just that divided by *your* hashrate. The contract retargets toward ~10 minutes between mints, so as more miners join, difficulty climbs and each mint takes longer.

**See every mint:** the live [Mint Explorer](https://34.148.123.122.nip.io/site/mining.html) on the official site lists all mints with block, time, transaction hash, miner, nonce and solution digest — read straight from the chain, refreshing every 30 seconds.

## Rules

- **Mining is open to anyone.** No permission, no allowlist, no staking. The contract does not check whether you are a validator.
- **Mining runs on your own CPU.** Your machine does the guessing; the chain's nodes record the result.
- **You need PDOGE to pay for gas.** Get 1 free PDOGE a day from the faucet on the official site — https://34.148.123.122.nip.io/site/ ("Get free PDOGE" section). No sign-up.
- **You need your own PDOGE node to send a mint** — the public RPC does not accept sends. Full node guide: [NODE_JOINING.md](NODE_JOINING.md).
- **Validators are separate from mining.** Anyone can run a node; validators are voted in by the existing signers. We prefer validators who also mine, but that is a policy, not a rule in the code. If you don't validate, mining is unaffected.
- **pBitcoin lives only on the PDOGE chain.** It is not bridged to mainnet. wPETH minting is paused after the Nov 28 chain wipe — PETH locked in the mainnet vault stays safe on Ethereum, but do not lock new PETH expecting wPETH right now.

## Sealer rewards

Sealing blocks also pays in pBitcoin, on top of the PDOGE gas fees the sealer already collects. The [SealerReward](contracts/SealerReward.sol) contract holds a pool of already-mined pBitcoin and pays **0.001 pBitcoin per block** to the sealer (`block.coinbase`).

- **Contract:** `0xC74a93AF53ceFAdD2F45496E4067F6b3EE545B09` — source: [contracts/SealerReward.sol](contracts/SealerReward.sol)
- **Rate:** 0.001 pBitcoin per block (100,000 base units at 8 decimals). The owner can change the rate; the pool is topped up from mined pBitcoin.
- **Pool:** funded with 500 pBitcoin at launch (Nov 28, 2026), topped up from mining as it pays out.
- **How to claim:** anyone can call `claim()` on the contract, but the payment always goes to the sealer of the current block, never the caller. A block with no claim is skipped — it is not paid retroactively. One payment per block.
- **Why it exists:** it ties validating to mining. Validators are still voted in by the existing signers (see [NODE_JOINING.md](NODE_JOINING.md)), and we still prefer validators who also mine — but now sealing itself earns the mined coin, so the people securing the chain are paid in the coin they mine.

The pool is not a mint: it only pays out pBitcoin that was already mined. It cannot create new supply. The contract is **unaudited** and experimental.

## Mine it — one command (after setup)

You need your own PDOGE node (the public RPC rejects sends), a little PDOGE for gas, and a miner key. Full node guide: [NODE_JOINING.md](NODE_JOINING.md).

```bash
git clone https://github.com/taylorbandzgang-rgb/pdoge.git
cd pdoge
npm install
npx hardhat compile

# Mine one block, then stop. Loop without --once to keep mining.
PBITCOIN_ADDRESS=0x9575766161412b548300c231D883224F85d60DbD \
PDOGE_RPC_URL=http://127.0.0.1:8545 \
MINER_PRIVATE_KEY=<your key, never share it> \
node scripts/mine-pbitcoin.js --once
```

What the miner does: reads the current challenge and target from the contract, searches nonces locally until it finds one whose hash is below target, then calls `mint(nonce, digest)` on the contract. If someone else solves the challenge first, your attempt fails and the miner just moves on to the fresh challenge. The miner is `scripts/mine-pbitcoin.js` in this repo — read it before running it.

## Verify it yourself

Don't take this page's word for it. Everything above is readable from the chain with no key and no trust:

```bash
# Same numbers, straight from the contract (read-only, public RPC):
PBITCOIN_ADDRESS=0x9575766161412b548300c231D883224F85d60DbD node scripts/pbitcoin-status.js

# Or raw RPC — totalSupply() as of Nov 28 is 0x68c6171400 (4,500.0 pBitcoin = 450,000,000,000 base units):
curl -s -X POST https://34.148.123.122.nip.io -H 'Content-Type: application/json' \
  -d '{"jsonrpc":"2.0","id":1,"method":"eth_call","params":[{"to":"0x9575766161412b548300c231D883224F85d60DbD","data":"0x18160ddd"},"latest"]}'
```

Read the contract source before trusting it: [contracts/pBitcoin.sol](contracts/pBitcoin.sol). It has no owner, no premine, no pause, no admin mint — the deployer got nothing, supply was 0 at deploy, and every token enters circulation only through `mint()`. It is **unaudited** and experimental.

## Why this is interesting

- **Fair launch.** No premine, no ICO, no team allocation. The first 50 pBitcoin on this chain were mined in the open, on-chain, like every mint after them will be.
- **Fixed 21M cap, Bitcoin-style halvings.** Reward starts at 50 per mint and halves at 10.5M, 15.75M, 18.375M… minted. When the reward rounds to zero, mining is over.
- **Mining is pure open PoW inside the contract.** No permission, no allowlist, no staking. Anyone with a CPU and a node can mine — the 0xBitcoin (EIP-918) pattern, rebuilt for this chain.
- **The chain is still early and needs independent nodes.** Today there is one validator. Outside nodes can join ([NODE_JOINING.md](NODE_JOINING.md)) and validators are voted in by existing signers. More nodes make the chain real instead of a demo.
- **Experimental, stated plainly.** This is a small PoA chain, contracts are unaudited, pBitcoin has no market price and no pool yet. Don't put in more than you can lose.

## How you can help

- **Run a full node.** Follow [NODE_JOINING.md](NODE_JOINING.md) — geth 1.13.15, the genesis file, and the bootnode are all in there. A synced node is the most useful thing you can do for the chain.
- **Mine pBitcoin and keep some.** Mine a few mints, hold them, and show the chain has miners who aren't the operator.
- **Report issues / improve the miner.** The JS miner does ~18k hashes/sec — a faster miner, a pool, or a better difficulty display are all real contributions. Open an issue or a PR.
- **Add liquidity later, if/when a pool appears.** There is no pBitcoin pool yet — there can't be one until mined supply exists. When someone seeds one, it'll be listed here.

## Links

- **Contract source:** [contracts/pBitcoin.sol](contracts/pBitcoin.sol)
- **Sealer rewards:** [contracts/SealerReward.sol](contracts/SealerReward.sol) — pays 0.001 pBitcoin per block to the sealer; contract `0xC74a93AF53ceFAdD2F45496E4067F6b3EE545B09`
- **Miner:** [scripts/mine-pbitcoin.js](scripts/mine-pbitcoin.js) · **Live status script:** [scripts/pbitcoin-status.js](scripts/pbitcoin-status.js)
- **Run a node:** [NODE_JOINING.md](NODE_JOINING.md)
- **Official site:** https://34.148.123.122.nip.io/site/ — faucet, mining page, and the rules
- **Chain:** PDOGE, chain ID 42069, RPC https://34.148.123.122.nip.io
- **Main repo:** [README.md](README.md)
