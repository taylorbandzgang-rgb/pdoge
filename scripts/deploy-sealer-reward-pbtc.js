// Deploy SealerRewardPBTC (pays the block sealer in PseudoBitcoin) to the PDOGE chain.
//   1. Compile:  npx hardhat compile
//   2. Run on the GCE VM only (it needs the live operator key). The VM's
//      /etc/pdoge/pdoge-relayer.env holds the current operator key; the
//      deploy runs with OPERATOR_PRIVATE_KEY from the environment.
//   3. Deploy (NO funding yet):  node scripts/deploy-sealer-reward-pbtc.js
//
// Deploys SealerRewardPBTC with PseudoBitcoin 0x3d85f98106b6711A4adE14ED86655bd25C2Cd96e
// and a 0.001 pBTC per-block reward. The pool is NOT funded here — there is
// no pBTC in existence yet (totalSupply is 0 until the first mints after
// block 15000). Fund it later with fund() once pBTC has been mined.
// Requires .env with OPERATOR_PRIVATE_KEY. NEVER commit .env.
import dotenv from "dotenv";
dotenv.config();
import { readFile } from "node:fs/promises";
import { ethers } from "ethers";
import { Sender } from "./tx.js";

const RPC_URL = process.env.PDOGE_RPC_URL || "http://127.0.0.1:8545";
const PBTC = "0x3d85f98106b6711A4adE14ED86655bd25C2Cd96e";
const REWARD_PER_BLOCK = 100000n; // 0.001 pBTC (8 decimals)

async function artifact(name) {
  const raw = await readFile(`./artifacts/contracts/${name}.sol/${name}.json`, "utf8");
  return JSON.parse(raw);
}

async function main() {
  // Safety: only localhost RPCs. The live chain is reached through the VM's
  // own 127.0.0.1:8545 — never through the public URL.
  if (!/^https?:\/\/(127\.0\.0\.1|localhost)(:\d+)?\//.test(RPC_URL) && !/^https?:\/\/(127\.0\.0\.1|localhost)(:\d+)?$/.test(RPC_URL)) {
    throw new Error(`Refusing non-localhost RPC URL: ${RPC_URL}. This script only deploys to a local test node or the VM-local RPC.`);
  }

  const key = process.env.OPERATOR_PRIVATE_KEY || "";
  if (!key) throw new Error("Set OPERATOR_PRIVATE_KEY in .env (never commit it, never paste it in chat)");

  const provider = new ethers.JsonRpcProvider(RPC_URL);
  const wallet = new ethers.Wallet(key, provider);
  const sender = new Sender(provider, wallet);
  await sender.init();

  const net = await provider.getNetwork();
  if (net.chainId !== 42069n) throw new Error(`Wrong chain! Expected 42069 (PDOGE), got ${net.chainId}`);

  const bal = await provider.getBalance(wallet.address);
  console.log("Deploying SealerRewardPBTC with:", wallet.address);
  console.log("PDOGE balance:", ethers.formatEther(bal));
  if (bal === 0n) throw new Error("Operator has no PDOGE — fund it first");

  const pbtc = new ethers.Contract(
    PBTC,
    ["function balanceOf(address) view returns (uint256)", "function totalSupply() view returns (uint256)"],
    wallet
  );
  const totalSupply = await pbtc.totalSupply();
  const opPbtc = await pbtc.balanceOf(wallet.address);
  console.log("PseudoBitcoin totalSupply:", ethers.formatUnits(totalSupply, 8), "pBTC");
  console.log("Operator pBTC balance:", ethers.formatUnits(opPbtc, 8), "pBTC");
  console.log("NOTE: pool is NOT funded — no pBTC exists yet. Fund it with fund() once pBTC has been mined (after block 15000).");

  const { abi, bytecode } = await artifact("SealerRewardPBTC");
  const reward = await sender.deploy(abi, bytecode, PBTC, REWARD_PER_BLOCK);
  const addr = await reward.getAddress();
  console.log("SealerRewardPBTC deployed to:", addr);
  console.log("pbtc:", await reward.pbtc());
  console.log("rewardPerBlock:", ethers.formatUnits(await reward.rewardPerBlock(), 8), "pBTC");
  console.log("owner:", await reward.owner());
  console.log("pool balance:", ethers.formatUnits(await reward.balance(), 8), "pBTC (0 — fund after the first pBTC mints)");
  console.log("SEALER_REWARD_PBTC_ADDRESS=" + addr);
}

main().catch((e) => { console.error(e.message || e); process.exit(1); });
