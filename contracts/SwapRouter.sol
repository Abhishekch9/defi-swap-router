// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "@openzeppelin/contracts/access/Ownable.sol";
import "@openzeppelin/contracts/utils/ReentrancyGuard.sol";

interface IUniswapV3Router {
    struct ExactInputSingleParams {
        address tokenIn;
        address tokenOut;
        uint24 fee;
        address recipient;
        uint256 deadline;
        uint256 amountIn;
        uint256 amountOutMinimum;
        uint160 sqrtPriceLimitX96;
    }
    function exactInputSingle(ExactInputSingleParams calldata params) external payable returns (uint256 amountOut);
}

interface ISushiSwapRouter {
    function swapExactTokensForTokens(
        uint amountIn,
        uint amountOutMin,
        address[] calldata path,
        address to,
        uint deadline
    ) external returns (uint[] memory amounts);

    function getAmountsOut(uint amountIn, address[] calldata path)
        external view returns (uint[] memory amounts);
}

/// @title DeFi Swap Router
/// @notice Routes token swaps across Uniswap V3 and SushiSwap for best price
/// @dev Compares quotes and executes on the cheaper venue
contract SwapRouter is Ownable, ReentrancyGuard {
    IUniswapV3Router public immutable uniswapRouter;
    ISushiSwapRouter public immutable sushiRouter;

    uint256 public constant MAX_SLIPPAGE_BPS = 1000; // 10% max
    uint256 public defaultSlippageBps = 50;           // 0.5% default

    event SwapExecuted(
        address indexed user,
        address tokenIn,
        address tokenOut,
        uint256 amountIn,
        uint256 amountOut,
        string venue
    );

    event SlippageUpdated(uint256 oldSlippage, uint256 newSlippage);

    constructor(
        address _uniswapRouter,
        address _sushiRouter
    ) Ownable(msg.sender) {
        uniswapRouter = IUniswapV3Router(_uniswapRouter);
        sushiRouter   = ISushiSwapRouter(_sushiRouter);
    }

    /// @notice Execute a swap on the best available venue
    /// @param tokenIn  Address of the input token
    /// @param tokenOut Address of the output token
    /// @param amountIn Exact amount of tokenIn to sell
    /// @param slippageBps Slippage tolerance in basis points (50 = 0.5%)
    function swap(
        address tokenIn,
        address tokenOut,
        uint256 amountIn,
        uint256 slippageBps
    ) external nonReentrant returns (uint256 amountOut) {
        require(slippageBps <= MAX_SLIPPAGE_BPS, "Slippage too high");
        require(amountIn > 0, "Zero amount");

        IERC20(tokenIn).transferFrom(msg.sender, address(this), amountIn);

        (uint256 uniQuote, uint256 sushiQuote) = getQuotes(tokenIn, tokenOut, amountIn);

        uint256 amountOutMin = (amountIn * (10000 - slippageBps)) / 10000;

        if (uniQuote >= sushiQuote) {
            amountOut = _swapUniswap(tokenIn, tokenOut, amountIn, amountOutMin);
            emit SwapExecuted(msg.sender, tokenIn, tokenOut, amountIn, amountOut, "UniswapV3");
        } else {
            amountOut = _swapSushi(tokenIn, tokenOut, amountIn, amountOutMin);
            emit SwapExecuted(msg.sender, tokenIn, tokenOut, amountIn, amountOut, "SushiSwap");
        }

        IERC20(tokenOut).transfer(msg.sender, amountOut);
    }

    /// @notice Get price quotes from both venues without executing
    function getQuotes(
        address tokenIn,
        address tokenOut,
        uint256 amountIn
    ) public view returns (uint256 uniQuote, uint256 sushiQuote) {
        // Sushi quote via getAmountsOut
        address[] memory path = new address[](2);
        path[0] = tokenIn;
        path[1] = tokenOut;
        try sushiRouter.getAmountsOut(amountIn, path) returns (uint[] memory amounts) {
            sushiQuote = amounts[1];
        } catch {
            sushiQuote = 0;
        }

        // Uni V3 quote approximation (in production use Quoter contract)
        uniQuote = sushiQuote; // placeholder — integrate QuoterV2 off-chain
    }

    function _swapUniswap(
        address tokenIn,
        address tokenOut,
        uint256 amountIn,
        uint256 amountOutMin
    ) internal returns (uint256) {
        IERC20(tokenIn).approve(address(uniswapRouter), amountIn);
        return uniswapRouter.exactInputSingle(
            IUniswapV3Router.ExactInputSingleParams({
                tokenIn: tokenIn,
                tokenOut: tokenOut,
                fee: 3000,
                recipient: address(this),
                deadline: block.timestamp + 300,
                amountIn: amountIn,
                amountOutMinimum: amountOutMin,
                sqrtPriceLimitX96: 0
            })
        );
    }

    function _swapSushi(
        address tokenIn,
        address tokenOut,
        uint256 amountIn,
        uint256 amountOutMin
    ) internal returns (uint256) {
        IERC20(tokenIn).approve(address(sushiRouter), amountIn);
        address[] memory path = new address[](2);
        path[0] = tokenIn;
        path[1] = tokenOut;
        uint[] memory amounts = sushiRouter.swapExactTokensForTokens(
            amountIn,
            amountOutMin,
            path,
            address(this),
            block.timestamp + 300
        );
        return amounts[amounts.length - 1];
    }

    /// @notice Update default slippage tolerance (owner only)
    function setDefaultSlippage(uint256 newSlippageBps) external onlyOwner {
        require(newSlippageBps <= MAX_SLIPPAGE_BPS, "Too high");
        emit SlippageUpdated(defaultSlippageBps, newSlippageBps);
        defaultSlippageBps = newSlippageBps;
    }

    /// @notice Rescue stuck tokens (owner only)
    function rescueTokens(address token, uint256 amount) external onlyOwner {
        IERC20(token).transfer(owner(), amount);
    }
}
