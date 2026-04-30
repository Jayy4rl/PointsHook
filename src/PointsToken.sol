// SPDX-License-Identifier: MIT
pragma solidity 0.8.26;

import {ERC20} from "@openzeppelin/contracts/token/ERC20/ERC20.sol";

contract PointsToken is ERC20 {
    address public hook;

    constructor(address _hook) ERC20("Points", "PTS") {
        hook = _hook;
    }

    function mint(address to, uint256 amount) external {
        require(msg.sender == hook);
        _mint(to, amount);
    }
}
