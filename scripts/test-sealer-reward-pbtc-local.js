// Local test for SealerRewardPBTC — run against a local Hardhat node only.
//   1. npx hardhat node --port 8546 --chain-id 42069   (separate terminal)
//   2. MINER_PRIVATE_KEY=<throwaway test key> node scripts/test-sealer-reward-pbtc-local.js
// Uses only the local node's throwaway test account. Never run against live
// chain / mainnet with this script. The mock token stands in for pBTC
// (real pBTC has totalSupply 0 until the first mints after block 15000,
// so it cannot fund a pool yet — the mock lets the claim logic be tested).
// Uses the Sender class (scripts/tx.js) because the local node can serve a
// receipt before its nonce state catches up — back-to-back txs need local
// nonce tracking.
import { readFile } from "node:fs/promises";
import { ethers } from "ethers";
import { Sender } from "./tx.js";

const RPC_URL = process.env.PDOGE_RPC_URL || "http://127.0.0.1:8546";
const KEY = process.env.MINER_PRIVATE_KEY || "";
if (!KEY) throw new Error("Set MINER_PRIVATE_KEY to a local test-node throwaway key");

const T = (n) => ethers.parseUnits(n.toString(), 8); // tokens -> base units
let failures = 0;
function check(label, cond, detail = "") {
  console.log(`${cond ? "PASS" : "FAIL"}  ${label}${detail ? " — " + detail : ""}`);
  if (!cond) failures += 1;
}

async function artifact(name) {
  return JSON.parse(await readFile(`./artifacts/contracts/${name}.sol/${name}.json`, "utf8"));
}

async function main() {
  const provider = new ethers.JsonRpcProvider(RPC_URL);
  const wallet = new ethers.Wallet(KEY, provider);
  const sender = new Sender(provider, wallet);
  await sender.init();
  const net = await provider.getNetwork();
  check("chain is 42069", net.chainId === 42069n, `got ${net.chainId}`);

  // --- Deploy mock token, mint 1000 to the tester ---
  const mock = await artifact("MockERC20");
  const token = await sender.deploy(mock.abi, mock.bytecode);
  const tokenAddr = await token.getAddress();
  console.log("MockERC20 deployed (LOCAL TEST ONLY):", tokenAddr);
  await sender.call(token, "mint", wallet.address, T(1000));
  check("tester holds 1000 mock tokens", (await token.balanceOf(wallet.address)) === T(1000));

  // --- Deploy SealerRewardPBTC: 0.001 per block, funded with 500 ---
  const sr = await artifact("SealerRewardPBTC");
  const reward = await sender.deploy(sr.abi, sr.bytecode, tokenAddr, 100000n); // 100000 base units = 0.001
  const rewardAddr = await reward.getAddress();
  console.log("SealerRewardPBTC deployed (LOCAL TEST ONLY):", rewardAddr);
  check("pbtc is the mock token", (await reward.pbtc()) === tokenAddr);
  check("rewardPerBlock is 0.001", (await reward.rewardPerBlock()) === 100000n);
  check("owner is the deployer", (await reward.owner()) === wallet.address);

  // Fund the pool with 500 via direct transfer.
  await sender.call(token, "transfer", rewardAddr, T(500));
  check("pool holds 500", (await reward.balance()) === T(500));

  // --- claim() pays block.coinbase (the block's sealer) ---
  // On a local Hardhat node the coinbase is a fixed address (not the tester),
  // so we check the coinbase's balance, not the tester's. On the live PDOGE
  // chain (Clique), block.coinbase IS the signer who sealed the block.
  const receipt = await sender.call(reward, "claim");
  const block = await provider.getBlock(receipt.blockNumber);
  const sealer = block.miner;
  console.log("claim block sealer (coinbase):", sealer);
  const sealerBal = await token.balanceOf(sealer);
  check("claim pays 0.001 to the sealer (coinbase)", sealerBal === 100000n, `got ${ethers.formatUnits(sealerBal, 8)}`);
  check("pool drops to 499.999", (await reward.balance()) === T(500) - 100000n);
  check("lastPaidBlock is the claim block", (await reward.lastPaidBlock()) === BigInt(receipt.blockNumber));

  // --- Second claim in a new block pays the (same) sealer again ---
  const receipt2 = await sender.call(reward, "claim");
  const block2 = await provider.getBlock(receipt2.blockNumber);
  const sealerBal2 = await token.balanceOf(block2.miner);
  check("second claim in a new block pays again", sealerBal2 === 200000n, `got ${ethers.formatUnits(sealerBal2, 8)}`);

  // --- setRate (owner only) ---
  await sender.call(reward, "setRate", 200000n);
  check("owner can set rate to 0.002", (await reward.rewardPerBlock()) === 200000n);
  await sender.call(reward, "setRate", 100000n);
  check("rate restored to 0.001", (await reward.rewardPerBlock()) === 100000n);

  // --- withdraw (owner only) recovers funds ---
  await sender.call(reward, "withdraw", T(100));
  check("owner can withdraw 100 back", (await reward.balance()) === T(500) - 200000n - T(100));

  console.log(failures === 0 ? "ALL CHECKS PASSED" : `${failures} CHECK(S) FAILED`);
  process.exit(failures === 0 ? 0 : 1);
}

main().catch((e) => { console.error(e.message || e); process.exit(1); });
