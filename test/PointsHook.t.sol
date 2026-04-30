// SPDX-License-Identifier: MIT
pragma solidity 0.8.26;

import {Test} from "forge-std/Test.sol";
import {ERC20Mock} from "@openzeppelin/contracts/mocks/token/ERC20Mock.sol";
import {PointsHook} from "../src/PointsHook.sol";
import {PointsToken} from "../src/PointsToken.sol";
import {PoolKey} from "v4-core/types/PoolKey.sol";
import {IPoolManager} from "v4-core/interfaces/IPoolManager.sol";
import {PoolManager} from "v4-core/PoolManager.sol";
import {Currency} from "v4-core/types/Currency.sol";
import {IHooks} from "v4-core/interfaces/IHooks.sol";
import {BalanceDelta, BalanceDeltaLibrary} from "v4-core/types/BalanceDelta.sol";
import {BeforeSwapDelta, BeforeSwapDeltaLibrary} from "v4-core/types/BeforeSwapDelta.sol";
import {PoolSwapTest} from "v4-core/test/PoolSwapTest.sol";
import {PoolModifyLiquidityTest} from "v4-core/test/PoolModifyLiquidityTest.sol";
import {TickMath} from "v4-core/libraries/TickMath.sol";

contract PointsHookTest is Test {
    ERC20Mock tokenA;
    IPoolManager poolManager;
    PointsToken pointsToken;
    PointsHook hook;
    PoolKey poolKey;
    PoolSwapTest swapRouter;
    PoolModifyLiquidityTest modifyLiquidityRouter;

    address hookAddress = address(uint160(0x440));

    function setUp() public {
        vm.deal(address(this), 100 ether);

        poolManager = new PoolManager(address(this));
        pointsToken = new PointsToken(hookAddress);
        swapRouter = new PoolSwapTest(poolManager);
        modifyLiquidityRouter = new PoolModifyLiquidityTest(poolManager);

        bytes memory hooksArgs = abi.encode(poolManager, address(pointsToken));
        deployCodeTo("PointsHook.sol:PointsHook", hooksArgs, hookAddress);

        hook = PointsHook(hookAddress);

        tokenA = new ERC20Mock();
        tokenA.mint(address(this), 100 ether);
        poolKey = PoolKey({
            currency0: Currency.wrap(address(0)),
            currency1: Currency.wrap(address(tokenA)),
            fee: 3000,
            tickSpacing: 60,
            hooks: IHooks(hookAddress)
        });

        uint160 sqrtPriceX96 = 79228162514264337593543950336;

        poolManager.initialize(poolKey, sqrtPriceX96);

        IPoolManager.ModifyLiquidityParams memory modifyParams = IPoolManager
            .ModifyLiquidityParams({
                tickLower: -60,
                tickUpper: 60,
                liquidityDelta: 10 ether,
                salt: 0
            });

        tokenA.approve(address(modifyLiquidityRouter), type(uint256).max);
        bytes memory hookData = abi.encode(address(this));
        modifyLiquidityRouter.modifyLiquidity{value: 10 ether}(
            poolKey,
            modifyParams,
            hookData
        );
    }

    function test_afterSwap_awardsPoints() public {
        IPoolManager.SwapParams memory swapParams = IPoolManager.SwapParams({
            zeroForOne: true,
            amountSpecified: -0.1 ether,
            sqrtPriceLimitX96: TickMath.MIN_SQRT_PRICE + 1
        });

        bytes memory hookData = abi.encode(address(this));
        swapRouter.swap{value: 0.1 ether}(
            poolKey,
            swapParams,
            PoolSwapTest.TestSettings({
                takeClaims: false,
                settleUsingBurn: false
            }),
            hookData
        );

        assertGt(pointsToken.balanceOf(address(this)), 0);
    }

    function test_afterSwap_noHookData_reverts() public {
        IPoolManager.SwapParams memory swapParams = IPoolManager.SwapParams({
            zeroForOne: true,
            amountSpecified: -0.1 ether,
            sqrtPriceLimitX96: TickMath.MIN_SQRT_PRICE + 1
        });

        bytes memory hookData = new bytes(0);

        vm.expectRevert();
        swapRouter.swap{value: 0.1 ether}(
            poolKey,
            swapParams,
            PoolSwapTest.TestSettings({
                takeClaims: false,
                settleUsingBurn: false
            }),
            hookData
        );
    }

    function test_afterAddLiquidity_awardsPoints() public {
        tokenA.approve(address(modifyLiquidityRouter), type(uint256).max);
        IPoolManager.ModifyLiquidityParams memory modifyParams = IPoolManager
            .ModifyLiquidityParams({
                tickLower: -60,
                tickUpper: 60,
                liquidityDelta: 10 ether,
                salt: 0
            });

        bytes memory hookData = abi.encode(address(this));

        modifyLiquidityRouter.modifyLiquidity{value: 10 ether}(
            poolKey,
            modifyParams,
            hookData
        );
        assertGt(pointsToken.balanceOf(address(this)), 0);
    }

    receive() external payable {}
}
