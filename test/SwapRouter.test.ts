import { expect } from 'chai';
import { ethers } from 'hardhat';
import { loadFixture } from '@nomicfoundation/hardhat-toolbox/network-helpers';

describe('SwapRouter', () => {
  async function deployFixture() {
    const [owner, user] = await ethers.getSigners();

    // Deploy mock routers (in real tests, fork mainnet)
    const MockUniswap = await ethers.getContractFactory('MockUniswapRouter');
    const mockUni = await MockUniswap.deploy();

    const MockSushi = await ethers.getContractFactory('MockSushiRouter');
    const mockSushi = await MockSushi.deploy();

    const Router = await ethers.getContractFactory('SwapRouter');
    const router = await Router.deploy(
      await mockUni.getAddress(),
      await mockSushi.getAddress()
    );

    return { router, owner, user, mockUni, mockSushi };
  }

  it('deploys with correct router addresses', async () => {
    const { router, mockUni, mockSushi } = await loadFixture(deployFixture);
    expect(await router.uniswapRouter()).to.equal(await mockUni.getAddress());
    expect(await router.sushiRouter()).to.equal(await mockSushi.getAddress());
  });

  it('reverts when slippage exceeds max', async () => {
    const { router, user } = await loadFixture(deployFixture);
    await expect(
      router.connect(user).swap(
        ethers.ZeroAddress,
        ethers.ZeroAddress,
        1000n,
        1001n // over 10% MAX
      )
    ).to.be.revertedWith('Slippage too high');
  });

  it('reverts on zero amountIn', async () => {
    const { router, user } = await loadFixture(deployFixture);
    await expect(
      router.connect(user).swap(ethers.ZeroAddress, ethers.ZeroAddress, 0n, 50n)
    ).to.be.revertedWith('Zero amount');
  });

  it('only owner can update slippage', async () => {
    const { router, user } = await loadFixture(deployFixture);
    await expect(
      router.connect(user).setDefaultSlippage(100n)
    ).to.be.revertedWithCustomError(router, 'OwnableUnauthorizedAccount');
  });

  it('owner can update default slippage', async () => {
    const { router, owner } = await loadFixture(deployFixture);
    await router.connect(owner).setDefaultSlippage(100n);
    expect(await router.defaultSlippageBps()).to.equal(100n);
  });
});
