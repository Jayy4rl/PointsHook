// SPDX-License-Identifier: MIT
pragma solidity 0.8.26;

import {Script, console} from "forge-std/Script.sol";
import {IPoolManager} from "v4-core/interfaces/IPoolManager.sol";
import {PointsToken} from "../src/PointsToken.sol";
import {PointsHook} from "../src/PointsHook.sol";

contract DeployScript is Script {
    address constant POOL_MANAGER = 0x000000000004444c5dc75cB358380D2e3dE08A90;

    function run() external {
        uint256 privatekey = vm.envUint("PRIVATE_KEY");
        address deployer = vm.addr(privatekey);

        uint256 deployerNonce = vm.getNonce(deployer);
        address predictedToken = vm.computeCreateAddress(
            deployer,
            deployerNonce
        );

        uint256 salt;
        address hookAddress;
        bytes memory creationCode = abi.encodePacked(
            type(PointsHook).creationCode,
            abi.encode(POOL_MANAGER, predictedToken)
        );

        bytes32 bytecodeHash = keccak256(creationCode);
        for (salt = 0; salt < 1000000; salt++) {
            hookAddress = computeCreate2Address(
                bytes32(salt),
                bytecodeHash,
                deployer
            );
            if (uint160(hookAddress) & 0x3FFF == 0x440) break;
        }

        vm.startBroadcast(privatekey);
        PointsToken token = new PointsToken(hookAddress);
        new PointsHook{salt: bytes32(salt)}(IPoolManager(POOL_MANAGER), token);
        console.log("PointsToken:", address(token));
        console.log("PointsHook:", hookAddress);
        vm.stopBroadcast();
    }
}
