# defi-swap-router

A production-ready smart contract + TypeScript SDK for executing optimal token swaps across Uniswap V3 and SushiSwap, with built-in slippage protection, gas estimation, and best-price routing.

![Solidity](https://img.shields.io/badge/Solidity-0.8.20-363636?logo=solidity)
![TypeScript](https://img.shields.io/badge/TypeScript-5.0-3178C6?logo=typescript)
![Hardhat](https://img.shields.io/badge/Hardhat-2.19-yellow)
![License](https://img.shields.io/badge/License-MIT-green)

## What It Does

DeFi traders and arbitrage bots use this to automatically route swaps through the most liquid pool — saving on fees without needing a frontend UI. The router queries both Uniswap V3 and SushiSwap, picks the best rate, and executes with a single transaction.

**Real-world use case:** Automated market makers and on-chain bots use this pattern to execute profitable swaps in a single call, avoiding MEV exposure and minimizing slippage on large orders.

## Features

- 🔁 Multi-DEX routing (Uniswap V3 + SushiSwap)
- ⚡ Gas-optimized swap execution
- 🛡️ Configurable slippage tolerance (default: 0.5%)
- 📊 Pre-swap price impact estimation
- 🔐 Permit2 support for gasless approvals
- 🧪 Full Hardhat test suite with mainnet fork

## Architecture

```
defi-swap-router/
├── contracts/
│   ├── SwapRouter.sol        # Core routing contract
│   ├── interfaces/
│   │   ├── IUniswapV3.sol
│   │   └── ISushiSwap.sol
│   └── libraries/
│       └── PriceCalculator.sol
├── scripts/
│   ├── deploy.ts             # Deployment script
│   └── swap.ts               # Example swap execution
├── src/
│   ├── router.ts             # TypeScript SDK
│   ├── types.ts
│   └── utils.ts
└── test/
    └── SwapRouter.test.ts
```

## Quick Start

```bash
git clone https://github.com/yourusername/defi-swap-router
cd defi-swap-router
npm install
cp .env.example .env   # add your RPC URL + private key
npx hardhat compile
npx hardhat test
```

### Deploy to Mainnet Fork

```bash
npx hardhat node --fork https://eth-mainnet.g.alchemy.com/v2/YOUR_KEY
npx hardhat run scripts/deploy.ts --network localhost
```

### Execute a Swap (TypeScript SDK)

```typescript
import { SwapRouter } from './src/router';

const router = new SwapRouter({
  rpcUrl: process.env.RPC_URL!,
  privateKey: process.env.PRIVATE_KEY!,
  routerAddress: '0x...',
});

const tx = await router.swap({
  tokenIn: '0xA0b86991c6218b36c1d19D4a2e9Eb0cE3606eB48',  // USDC
  tokenOut: '0xC02aaA39b223FE8D0A0e5C4F27eAD9083C756Cc2', // WETH
  amountIn: '1000000000',  // 1000 USDC
  slippageTolerance: 0.5,  // 0.5%
  recipient: '0xYourAddress',
});

console.log('Swap tx:', tx.hash);
```

## Contract Addresses

| Network  | SwapRouter |
|----------|-----------|
| Mainnet  | `0x...` (deploy your own) |
| Sepolia  | `0x...` |

## Environment Variables

```env
RPC_URL=https://eth-mainnet.g.alchemy.com/v2/YOUR_KEY
PRIVATE_KEY=your_wallet_private_key
ETHERSCAN_API_KEY=your_etherscan_key
```

## Gas Benchmarks

| Operation | Gas Used |
|-----------|----------|
| Single-hop swap | ~120,000 |
| Multi-hop swap  | ~180,000 |
| Best-price route query | ~45,000 |

## License

MIT
