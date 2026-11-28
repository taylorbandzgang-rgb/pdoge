// Deploy SealerReward (pays the block sealer in pBitcoin) to the PDOGE chain.
//   1. Compile:  npx hardhat compile
//   2. Run on the GCE VM only (it needs the live operator key). The VM's
//      /etc/pdoge/pdoge-relayer.env holds the current operator key; the
//      deploy runs with OPERATOR_PRIVATE_KEY from the environment.
//   3. Deploy + fund:  node scripts/deploy-sealer-reward.js
//
// Deploys SealerReward with pBitcoin 0x9575766161412b548300c231D883224F85d60DbD
// and a 0.001 pBitcoin per-block reward, then funds the pool with 500 pBitcoin
// from the operator and runs one test claim to prove it pays the sealer.
// Requires .env with OPERATOR_PRIVATE_KEY. NEVER commit .env.
import dotenv from "dotenv";
dotenv.config();
import { readFile } from "node:fs/promises";
import { ethers } from "ethers";
import { Sender } from "./tx.js";

const RPC_URL = process.env.PDOGE_RPC_URL || "http://127.0.0.1:8545";
const PBITCOIN = "0x9575766161412b548300c231D883224F85d60DbD";
const REWARD_PER_BLOCK = 100000n; // 0.001 pBitcoin (8 decimals)
const FUND_AMOUNT = ethers.parseUnits("500", 8); // 500 pBitcoin

async function artifact(name) {
  const raw = await readFile(`./artifacts/contracts/${name}.sol/${name}.json`, "utf8");
  return JSON.parse(raw);
}

async function main() {
  const key = process.env.OPERATOR_PRIVATE_KEY || "";
  if (!key) throw new Error("Set OPERATOR_PRIVATE_KEY in .env (never commit it, never paste it in chat)");

  const provider = new ethers.JsonRpcProvider(RPC_URL);
  const wallet = new ethers.Wallet(key, provider);
  const sender = new Sender(provider, wallet);
  await sender.init();

  const net = await provider.getNetwork();
  if (net.chainId !== 42069n) throw new Error(`Wrong chain! Expected 42069 (PDOGE), got ${net.chainId}`);

  const bal = await provider.getBalance(wallet.address);
  console.log("Deploying SealerReward with:", wallet.address);
  console.log("PDOGE balance:", ethers.formatEther(bal));
  if (bal === 0n) throw new Error("Operator has no PDOGE — fund it first");

  const pbitcoin = new ethers.Contract(
    PBITCOIN,
    ["function balanceOf(address) view returns (uint256)", "function transfer(address,uint256) returns (bool)"],
    wallet
  );
  const opPbtc = await pbitcoin.balanceOf(wallet.address);
  console.log("Operator pBitcoin balance:", ethers.formatUnits(opPbtc, 8));
  if (opPbtc < FUND_AMOUNT) throw new Error(`Operator holds only ${ethers.formatUnits(opPbtc, 8)} pBitcoin — need ${ethers.formatUnits(FUND_AMOUNT, 8)} to fund the pool`);

  const { abi, bytecode } = await artifact("SealerReward");
  const reward = await sender.deploy(abi, bytecode, PBITCOIN, REWARD_PER_BLOCK);
  const addr = await reward.getAddress();
  console.log("SealerReward deployed to:", addr);
  console.log("pbitcoin:", await reward.pbitcoin());
  console.log("rewardPerBlock:", ethers.formatUnits(await reward.rewardPerBlock(), 8), "pBitcoin");
  console.log("owner:", await reward.owner());

  // Fund the pool with 500 pBitcoin (direct transfer from the operator).
  const fundTx = await pbitcoin.transfer(addr, FUND_AMOUNT, { nonce: sender.nonce++ });
  await fundTx.wait();
  console.log("Pool funded with 500 pBitcoin. Pool balance:", ethers.formatUnits(await reward.balance(), 8), "pBitcoin");

  // One test claim: proves claim() pays block.coinbase (the sealer).
  const claimTx = await reward.claim({ nonce: sender.nonce++ });
  const receipt = await claimTx.wait();
  console.log("Test claim mined in block:", receipt.blockNumber);
  console.log("Pool balance after test claim:", ethers.formatUnits(await reward.balance(), 8), "pBitcoin");
  console.log("lastPaidBlock:", (await reward.lastPaidBlock()).toString());
  console.log("SEALER_REWARD_ADDRESS=" + addr);
}

main().catch((e) => { console.error(e.message || e); process.exit(1); });
