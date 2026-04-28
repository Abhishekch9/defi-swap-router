import { ethers, JsonRpcProvider, Wallet, Contract } from 'ethers';

const ROUTER_ABI = [
  'function swap(address tokenIn, address tokenOut, uint256 amountIn, uint256 slippageBps) external returns (uint256)',
  'function getQuotes(address tokenIn, address tokenOut, uint256 amountIn) external view returns (uint256, uint256)',
  'event SwapExecuted(address indexed user, address tokenIn, address tokenOut, uint256 amountIn, uint256 amountOut, string venue)',
];

const ERC20_ABI = [
  'function approve(address spender, uint256 amount) external returns (bool)',
  'function allowance(address owner, address spender) external view returns (uint256)',
  'function decimals() external view returns (uint8)',
  'function symbol() external view returns (string)',
];

export interface SwapConfig {
  rpcUrl: string;
  privateKey: string;
  routerAddress: string;
}

export interface SwapParams {
  tokenIn: string;
  tokenOut: string;
  amountIn: string;        // human-readable, e.g. "1000" for 1000 USDC
  slippageTolerance?: number; // percentage, default 0.5
  recipient?: string;
}

export interface SwapQuote {
  uniswapV3: bigint;
  sushiSwap: bigint;
  bestVenue: 'UniswapV3' | 'SushiSwap';
  bestAmount: bigint;
}

export class SwapRouter {
  private provider: JsonRpcProvider;
  private signer: Wallet;
  private router: Contract;

  constructor(config: SwapConfig) {
    this.provider = new JsonRpcProvider(config.rpcUrl);
    this.signer   = new Wallet(config.privateKey, this.provider);
    this.router   = new Contract(config.routerAddress, ROUTER_ABI, this.signer);
  }

  async getQuote(params: Omit<SwapParams, 'slippageTolerance'>): Promise<SwapQuote> {
    const tokenContract = new Contract(params.tokenIn, ERC20_ABI, this.provider);
    const decimals = await tokenContract.decimals();
    const amountIn = ethers.parseUnits(params.amountIn, decimals);

    const [uniQuote, sushiQuote] = await this.router.getQuotes(
      params.tokenIn, params.tokenOut, amountIn
    );

    const bestVenue  = uniQuote >= sushiQuote ? 'UniswapV3' : 'SushiSwap';
    const bestAmount = uniQuote >= sushiQuote ? uniQuote    : sushiQuote;

    return { uniswapV3: uniQuote, sushiSwap: sushiQuote, bestVenue, bestAmount };
  }

  async swap(params: SwapParams): Promise<ethers.TransactionReceipt> {
    const tokenContract = new Contract(params.tokenIn, ERC20_ABI, this.signer);
    const decimals = await tokenContract.decimals();
    const amountIn = ethers.parseUnits(params.amountIn, decimals);

    // Ensure approval
    const allowance = await tokenContract.allowance(
      await this.signer.getAddress(),
      await this.router.getAddress()
    );
    if (allowance < amountIn) {
      console.log('Approving token spend...');
      const approveTx = await tokenContract.approve(
        await this.router.getAddress(),
        ethers.MaxUint256
      );
      await approveTx.wait();
      console.log('Approved ✓');
    }

    const slippageBps = Math.round((params.slippageTolerance ?? 0.5) * 100);

    console.log(`Swapping ${params.amountIn} tokens with ${slippageBps / 100}% slippage...`);
    const tx = await this.router.swap(
      params.tokenIn,
      params.tokenOut,
      amountIn,
      slippageBps
    );

    const receipt = await tx.wait();
    console.log(`Swap confirmed in block ${receipt.blockNumber} ✓`);
    return receipt;
  }
}
