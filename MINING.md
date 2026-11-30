# PseudoBitcoin (pBTC) Mining — State of the Chain

PseudoBitcoin is a mineable token that lives **only** on the PDOGE chain (chain ID **42069**). Fair launch, zero premine, fixed 21M cap, Bitcoin-style halvings.
Mining is proof-of-work inside the token contract — but only **validators** can mine. The contract checks validator status through the forked geth precompile at `0x100`.

> **pBitcoin is replaced.** The old pBitcoin contract (`0x9575766161412b548300c231D883224F85d60DbD`) stays on-chain but is abandoned. Its supply is stranded. PseudoBitcoin (pBTC) is the validator-only successor. The first pBTC contract (deployed Nov 28, 2026) was bricked by a difficulty-adjustment overflow and replaced Nov 30, 2026 by the current contract below (same name, same symbol, fixed math). Do not mine pBitcoin — mine pBTC.

> **Mining is live.** The precompile that lets the contract check validator status went live at block 15000 (Nov 29, 2026). The current contract was deployed Nov 30, 2026 and is mining now.

> **Numbers below are live as of 2026-11-30.** They change with every mint. Refresh them anytime with
`PSEUDOBITCOIN_ADDRESS=0x431d38134e1C3988A09AD3238681D9B926f8185E node scripts/pbitcoin-status.js` (read-only, no key needed) — it prints the same table from the
chain itself. (The status script reads the pBTC contract; point it at the pBTC address, not the old pBitcoin address.)

>
> **Chain wiped 2026-11-28:** the VM ran out of memory and geth recovered only to the Nov 13 state (block 281), starting a new history. Mining restarted from
there. pBitcoin supply was 4,500 as of Nov 28 — that supply is now stranded in the abandoned contract. pBTC starts from 0.
>

## Live status

| | |
|---|---|
| **Contract** | `0x431d38134e1C3988A09AD3238681D9B926f8185E` |
| **Name / symbol** | PseudoBitcoin / pBTC (an abbreviation, NOT the BTC ticker — this is *not* real Bitcoin) |
| **Decimals** | 8 |
| **Minted so far** | **350+ / 21,000,000** (deployed Nov 30, 2026 — mining live; run the status script for the live number) |
| **Reward era** | **0 — 50 pBTC per mint** (halves at 10,500,000 minted, then 15,750,000, then 18,375,000…) |

Successful mints, difficulty, and the next-mint estimate change constantly — run the status script above for the live numbers.

About that estimate: nobody knows the network hashrate, so there is no single "time to next mint." The expected work is the difficulty, and the time is just
that divided by *your* hashrate. The contract retargets toward ~10 minutes between mints, so as more miners join, difficulty climbs and each mint takes longer.

**See every mint:** the live [Mint Explorer](https://34.148.123.122.nip.io/site/mining.html) on the official site lists all mints with block, time, transaction
hash, miner, nonce and solution digest — read straight from the chain, refreshing every 30 seconds.

## Rules

- **Mining is validator-only.** You must be a current Clique validator. The contract checks `isValidator(msg.sender)` through the forked geth precompile at `0x100`. A non-validator's mint reverts, even with a valid proof-of-work digest. This is enforced in the code, not just a policy.
- **You must run the forked geth.** The precompile only exists in the PDOGE fork ([pdoge-geth](https://github.com/taylorbandzgang-rgb/pdoge-geth)). Stock geth has no `0x100` precompile, so `isValidator` returns false and minting reverts. The fork is gated to block 15000 — it is inert before then.
- **Validators are voted in by the existing signers.** No token stake, just a vote. Run a reliable synced node on the forked geth, then open a GitHub issue with your node's enode and address. We prefer validators who also mine, but mining itself requires being a validator — see [NODE_JOINING.md](NODE_JOINING.md).
- **Mining runs on your own CPU.** Your machine does the guessing; the chain's nodes record the result.
- **You need PDOGE to pay for gas.** Get 1 free PDOGE a day from the faucet on the official site — https://34.148.123.122.nip.io/site/ ("Get free PDOGE"
section). No sign-up.
- **You need your own PDOGE node to send a mint** — the public RPC does not accept sends. Full node guide: [NODE_JOINING.md](NODE_JOINING.md). Your node must run the forked geth.
- **If a validator goes offline, the chain keeps going.** The next signer seals after a short delay. The chain only stops if every signer is offline at once.
- **A validator can be removed by a vote of the existing signers.**
- **PseudoBitcoin lives only on the PDOGE chain.** It is not bridged to mainnet. wPETH minting is paused after the Nov 28 chain wipe — PETH locked in the mainnet
vault stays safe on Ethereum, but do not lock new PETH expecting wPETH right now.

## Sealer rewards

Sealing blocks also pays in PseudoBitcoin, on top of the PDOGE gas fees the sealer already collects. The SealerRewardPBTC contract holds a
pool of already-mined pBTC and pays **0.001 pBTC per block** to the sealer (`block.coinbase`).

- **Contract:** `0x7E8C32baB79BcC1cbaAa222262a232f2CC9049CB` — source: [contracts/SealerRewardPBTC.sol](contracts/SealerRewardPBTC.sol)
- **Rate:** 0.001 pBTC per block (100,000 base units at 8 decimals). The owner can change the rate; the pool is topped up from mined pBTC.
- **Pool:** funded from mined pBTC and topped up automatically toward 500 pBTC (10% of mined pBTC, hourly).
- **How to claim:** anyone can call `claim()` on the contract, but the payment always goes to the sealer of the current block, never the caller. A block with no
 claim is skipped — it is not paid retroactively. One payment per block.
- **Why it exists:** it ties validating to mining. Validators are voted in by the existing signers (see [NODE_JOINING.md](NODE_JOINING.md)), and sealing itself earns the mined coin, so the people securing the chain are paid in the coin they mine.

The pool is not a mint: it only pays out pBTC that was already mined. It cannot create new supply. The contract is **unaudited** and experimental.

(The old pBitcoin SealerReward, `0xC74a93AF53ceFAdD2F45496E4067F6b3EE545B09`, pays pBitcoin from the abandoned contract. It is superseded by the pBTC version above. The first pBTC SealerReward, `0x55F54133825A33f2f222e1821648735D05669239`, was tied to the bricked Nov 28 pBTC contract and is also superseded.)

## Mine it — one command (after setup)

You need your own PDOGE node running the **forked geth** (the public RPC rejects sends, and stock geth cannot mint), a little PDOGE for gas, and a validator key. Full node guide: [NODE_JOINING.md](NODE_JOINING.md). You must be a voted-in validator — a non-validator's mint reverts.

```bash
git clone https://github.com/taylorbandzgang-rgb/pdoge.git

cd pdoge

npm install

npx hardhat compile

# Mine one block, then stop. Loop without --once to keep mining.
# You MUST be a validator (voted in) or the mint reverts.
PSEUDOBITCOIN_ADDRESS=0x431d38134e1C3988A09AD3238681D9B926f8185E \
PDOGE_RPC_URL=http://127.0.0.1:8545 \
MINER_PRIVATE_KEY=<your validator key, never share it> \
node scripts/mine-pbitcoin.js --once
```

What the miner does: reads the current challenge and target from the contract, searches nonces locally until it finds one whose hash is below target, then calls
`mint(nonce, digest)` on the contract. The contract first checks you are a validator (via the `0x100` precompile) — if you are not, the mint reverts even with a valid digest. If someone else solves the challenge first, your attempt fails and the miner just moves on to the fresh challenge. The
miner is `scripts/mine-pbitcoin.js` in this repo — read it before running it. Point it at the pBTC address above.

## Verify it yourself

Don't take this page's word for it. Everything above is readable from the chain with no key and no trust:

```bash
# Same numbers, straight from the contract (read-only, public RPC):
PSEUDOBITCOIN_ADDRESS=0x431d38134e1C3988A09AD3238681D9B926f8185E node scripts/pbitcoin-status.js

# Or raw RPC — totalSupply() at deploy is 0x0 (0 pBTC, no premine):
curl -s -X POST https://34.148.123.122.nip.io -H 'Content-Type: application/json' \
  -d '{"jsonrpc":"2.0","id":1,"method":"eth_call","params":[{"to":"0x431d38134e1C3988A09AD3238681D9B926f8185E","data":"0x18160ddd"},"latest"]}'

# Check whether an address is a validator (precompile, live at/after block 15000):
# isValidator(address) — call the pBTC contract's isValidator() with your address.
```

Read the contract source before trusting it: [contracts/PseudoBitcoin.sol](contracts/PseudoBitcoin.sol) (in the pdoge-v2 repo — the live contract is a copy of that source). It has no owner, no premine, no pause, no admin mint — the
deployer got nothing, supply was 0 at deploy, and every token enters circulation only through `mint()` by a validator. It is **unaudited** and experimental.

## Why this is interesting

- **Fair launch, validator-only.** No premine, no ICO, no team allocation. The first 50 pBTC on this chain will be mined in the open, on-chain, by a validator, like every mint after them will
 be.
- **Fixed 21M cap, Bitcoin-style halvings.** Reward starts at 50 per mint and halves at 10.5M, 15.75M, 18.375M… minted. When the reward rounds to zero, mining
is over.
- **Mining is proof-of-work inside the contract, gated to validators.** The 0xBitcoin (EIP-918) pattern, rebuilt for this chain, with the validator check enforced by the forked geth precompile. Only the people securing the chain can mine the coin.
- **The chain is still early and needs independent nodes.** Today there is one validator. Outside nodes can join ([NODE_JOINING.md](NODE_JOINING.md)) and
validators are voted in by existing signers. More nodes make the chain real instead of a demo.
- **Experimental, stated plainly.** This is a small PoA chain, contracts are unaudited, pBTC has no market price and no pool yet. Don't put in more than you
 can lose.

## How you can help

- **Run a full node on the forked geth.** Follow [NODE_JOINING.md](NODE_JOINING.md) — the PDOGE fork, the genesis file, and the bootnode are all in there. A synced node is the most
useful thing you can do for the chain.
- **Become a validator and mine pBTC.** Run a node, get voted in, then mine and keep some. Show the chain has validators who aren't the operator.
- **Report issues / improve the miner.** The JS miner does ~18k hashes/sec — a faster miner, a pool, or a better difficulty display are all real contributions.
Open an issue or a PR.
- **Add liquidity later, if/when a pool appears.** There is no pBTC pool yet — there can't be one until mined supply exists. When someone seeds one, it'll
be listed here.

## Links

- **Contract source:** [contracts/PseudoBitcoin.sol](contracts/PseudoBitcoin.sol) (pdoge-v2 repo — the live contract is a copy of that source)
- **Old pBitcoin (abandoned):** [contracts/pBitcoin.sol](contracts/pBitcoin.sol) — `0x9575766161412b548300c231D883224F85d60DbD`, do not mine it
- **Sealer rewards (pBTC):** [contracts/SealerRewardPBTC.sol](contracts/SealerRewardPBTC.sol) — pays 0.001 pBTC per block to the sealer
- **Sealer rewards (pBitcoin, superseded):** [contracts/SealerReward.sol](contracts/SealerReward.sol) — `0xC74a93AF53ceFAdD2F45496E4067F6b3EE545B09`
- **Forked geth (required to mine):** [pdoge-geth](https://github.com/taylorbandzgang-rgb/pdoge-geth) — the precompile lives here, gated to block 15000
- **Miner:** [scripts/mine-pbitcoin.js](scripts/mine-pbitcoin.js) · **Live status script:** [scripts/pbitcoin-status.js](scripts/pbitcoin-status.js)
- **Run a node:** [NODE_JOINING.md](NODE_JOINING.md)
- **Official site:** https://34.148.123.122.nip.io/site/ — faucet, mining page, and the rules
- **Chain:** PDOGE, chain ID 42069, RPC https://34.148.123.122.nip.io
- **Main repo:** [README.md](README.md)
