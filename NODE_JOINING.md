# Run a PDOGE Node

PDOGE is a live, public EVM chain. Anyone can run a node and join it. Four steps, about ten minutes — plus a Go build for the forked geth.

> **You must run the forked geth.** The PDOGE chain runs a fork of geth 1.13.15 with a precompile at `0x100` that lets the PseudoBitcoin (pBTC) contract check validator status. Stock geth has no such precompile, so a stock-geth node cannot mint pBTC and will disagree with the chain once a contract calls `0x100` (after block 15000). Get the fork from [pdoge-geth](https://github.com/taylorbandzgang-rgb/pdoge-geth).

## What you need

| | |
|---|---|
| **Chain ID** | `42069` |
| **Geth** | **The PDOGE fork of geth 1.13.15** — [pdoge-geth](https://github.com/taylorbandzgang-rgb/pdoge-geth). Stock geth 1.13.15 will sync but cannot mint pBTC; geth 1.17+ dropped Clique and will refuse this chain |
| **Genesis** | `genesis.json` in this repo, or https://34.148.123.122.nip.io/site/genesis.json — same file, md5 `50b6b94ef1f576e6a74e9cc1170a09bd` |
| **Bootnode** | `enode://be97e1cf128a74f3d2d0f5cba5ab2dbd489456ead439b9f67b26147bcd86f2e3bde6597fef1d103f73e3bc77cc86b83ca16c52b19c4f5ffaadde9b00ab5ab544@34.148.123.122:30303` |

## Step 1 — Install the forked geth

Clone the fork and build it. You need Go 1.21. Build it statically so it runs anywhere (the VM runs Ubuntu 22.04):

```bash
git clone https://github.com/taylorbandzgang-rgb/pdoge-geth.git
cd pdoge-geth/go-ethereum
CGO_ENABLED=0 go build -o /usr/local/bin/geth113 ./cmd/geth
geth113 version   # expect: Geth, Version: 1.13.15-stable
```

We install it as `geth113` so it doesn't clash with any other geth on your machine. Do not use stock geth, and do not use a newer geth.

## Step 2 — Get the genesis and initialise

```bash
curl -LO https://raw.githubusercontent.com/taylorbandzgang-rgb/pdoge/main/genesis.json

geth113 --datadir ./pdoge-data init genesis.json
```

This loads the live state: PseudoBitcoin (pBTC) and every wallet balance, all at the same addresses as the live chain. (The old pBitcoin contract is still in the state but is abandoned — do not mine it. The chain mines pBTC now.)

## Step 3 — Start the node and connect to the bootnode

```bash
geth113 --datadir ./pdoge-data \
  --networkid 42069 \
  --port 30303 \
  --http --http.addr 127.0.0.1 --http.port 8545 \
  --http.api eth,net,web3,clique,admin \
  --syncmode full
```

Then, in a second terminal, attach and add the bootnode:

```bash
geth113 attach ./pdoge-data/geth.ipc

>
admin.addPeer("enode://be97e1cf128a74f3d2d0f5cba5ab2dbd489456ead439b9f67b26147bcd86f2e3bde6597fef1d103f73e3bc77cc86b83ca16c52b19c4f5ffaadde9b00ab5ab544@34.148.123.122:30303")

```

Discovery is on, so your node may find peers on its own — if it hasn't peered up within a minute, `admin.addPeer` above is the reliable path. Make sure TCP/UDP **30303** is reachable from the internet, or your node can't be dialled back.

## Step 4 — Check you're synced

```bash
> eth.chainId      # 42069
> eth.syncing      # false when caught up
> eth.blockNumber  # should match the live chain
```

That's it — you're on the live chain. To use it in MetaMask: RPC `https://34.148.123.122.nip.io`, chain ID `42069`, symbol `PDOGE`.

## Want to seal blocks?

The chain has a single signer today (the operator, `0xD843A526EC1DDc009510c2cd3403f06b2094C356`). New validators are voted in by the existing signers — no token
stake, just a vote. Run a reliable synced node on the forked geth, then open a GitHub issue with your node's enode and address, and an existing signer will propose you with
`clique.propose("0xYourAddress", true)`.

- **Mining is validator-only.** Only a current Clique validator can mint PseudoBitcoin (pBTC). The contract checks validator status through the forked geth precompile at `0x100`. If you are not a validator, your mint reverts even with a valid proof-of-work digest. Becoming a validator is what lets you mine — see [MINING.md](MINING.md).
- **If a validator goes offline, the chain keeps going.** The next signer seals after a short delay. The chain only stops if every signer is offline at once.
- **A validator can be removed by a vote of the existing signers.**
- **Sealing pays in PseudoBitcoin.** The SealerRewardPBTC contract pays **0.001 pBTC per block** to the sealer (`block.coinbase`), on
top of the PDOGE gas fees. The pool is funded from mined pBTC once mining starts. Anyone can call `claim()` on the contract, but the payment always
goes to the sealer of the current block, never the caller. Details:
[MINING.md](MINING.md#sealer-rewards).

## Gas: you need PDOGE, not PETH

PDOGE is the chain's native gas token. **PETH cannot pay for gas** — it's an ERC20 on Ethereum mainnet. To get starter PDOGE, use the free faucet on the site —
https://34.148.123.122.nip.io/site/ , "Get free PDOGE" section: 1 PDOGE per address per day, no sign-up. Or open a GitHub issue with your PDOGE address and the
operator will fund enough for gas.

## If it breaks

- **"Geth only supports PoS networks"** — you're on geth 1.17+. Use the forked geth 1.13.15.
- **"clique does not support shanghai fork"** — wrong genesis or geth too new. Use the genesis above and the forked geth 1.13.15. The chain is pre-Shanghai by design.
- **"GLIBC_2.38 not found"** — you built the forked geth dynamically linked on a newer OS. Rebuild it statically: `CGO_ENABLED=0 go build -o /usr/local/bin/geth113 ./cmd/geth`. The static binary runs on Ubuntu 22.04.
- **Node won't peer** — check TCP/UDP 30303 is open, then `admin.addPeer` with the enode above. If your enode shows `discport=0`, you started with
`--nodiscover`; restart without it.
- **Wrong chain / empty state** — you initialised with the wrong genesis. Wipe it (`rm -rf ./pdoge-data`) and re-init with the genesis from this repo.
