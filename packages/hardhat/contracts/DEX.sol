// SPDX-License-Identifier: MIT

pragma solidity >=0.8.0 <0.9.0;

import "@openzeppelin/contracts/token/ERC20/IERC20.sol";

/**
 * @title DEX Template
 * @author stevepham.eth and m00npapi.eth
 * @notice Empty DEX.sol that just outlines what features could be part of the challenge (up to you!)
 * @dev We want to create an automatic market where our contract will hold reserves of both ETH and 🎈 Balloons. These reserves will provide liquidity that allows anyone to swap between the assets.
 * NOTE: functions outlined here are what work with the front end of this challenge. Also return variable names need to be specified exactly may be referenced (It may be helpful to cross reference with front-end code function calls).
 */
contract DEX {
    /* ========== GLOBAL VARIABLES ========== */

    IERC20 token; //instantiates the imported contract
    uint256 public totalLiquidity; //total number of liquidity tokens (LPTs) that have been minted
    uint256 public ethReserves; //total amount of ETH that have been deposited into the DEX
    uint256 public tokenReserves; //total amount of tokens that have been deposited into the DEX
    mapping(address => uint256) public liquidity; //the liquidity of each user of our DEX!

    /* ========== EVENTS ========== */

    /**
     * @notice Emitted when ethToToken() swap transacted
     */
    event EthToTokenSwap(address swapper, uint256 tokenOutput, uint256 ethInput);

    /**
     * @notice Emitted when tokenToEth() swap transacted
     */
    event TokenToEthSwap(address swapper, uint256 tokensInput, uint256 ethOutput);

    /**
     * @notice Emitted when liquidity provided to DEX and mints LPTs.
     */
    event LiquidityProvided(address liquidityProvider, uint256 liquidityMinted, uint256 ethInput, uint256 tokensInput);

    /**
     * @notice Emitted when liquidity removed from DEX and decreases LPT count within DEX.
     */
    event LiquidityRemoved(
        address liquidityRemover, uint256 liquidityWithdrawn, uint256 tokensOutput, uint256 ethOutput
    );

    /**
     * @notice Emitted when approve() function is called
     */
    event Approve(address spender, uint256 amount);

    //LiquidityWithdrawn
    event LiquidityWithdrawn(
        address liquidityRemover, uint256 liquidityWithdrawn, uint256 ethOutput, uint256 tokenOutput
    );

    /* ========== CONSTRUCTOR ========== */

    constructor(address tokenAddr) {
        token = IERC20(tokenAddr); //specifies the token address that will hook into the interface and be used through the variable 'token'
    }

    /* ========== MUTATIVE FUNCTIONS ========== */

    /**
     * @notice initializes amount of tokens that will be transferred to the DEX itself from the erc20 contract mintee (and only them based on how Balloons.sol is written). Loads contract up with both ETH and Balloons.
     * @param tokens amount to be transferred to DEX
     * @return totalLiquidity is the number of LPTs minting as a result of deposits made to DEX contract
     * NOTE: since ratio is 1:1, this is fine to initialize the totalLiquidity (wrt to balloons) as equal to eth balance of contract.
     */
    function init(uint256 tokens) public payable returns (uint256) {
        //initializes amount of tokens that will be transferred to the DEX itself from the erc20 contract mintee (and only them based on how Balloons.sol is written). Loads contract up with both ETH and Balloons.
        token.transferFrom(msg.sender, address(this), tokens);
        ethReserves = msg.value;
        tokenReserves = tokens;
        totalLiquidity = tokens;
        liquidity[msg.sender] = tokens;
        return tokens;
    }

    /**
     * @notice returns yOutput, or yDelta for xInput (or xDelta)
     * @dev Follow along with the [original tutorial](https://medium.com/@austin_48503/%EF%B8%8F-minimum-viable-exchange-d84f30bd0c90) Price section for an understanding of the DEX's pricing model and for a price function to add to your contract. You may need to update the Solidity syntax (e.g. use + instead of .add, * instead of .mul, etc). Deploy when you are done.
     */
    function price(uint256 xInput, uint256 xReserves, uint256 yReserves) public pure returns (uint256 yOutput) {
        uint256 xInputWithFee = xInput * 997;
        uint256 numerator = xInputWithFee * yReserves;
        uint256 denominator = (xReserves * 1000) + xInputWithFee;
        return (numerator / denominator);
    }

    /**
     * @notice returns liquidity for a user.
     * NOTE: this is not needed typically due to the `liquidity()` mapping variable being public and having a getter as a result. This is left though as it is used within the front end code (App.jsx).
     * NOTE: if you are using a mapping liquidity, then you can use `return liquidity[lp]` to get the liquidity for a user.
     * NOTE: if you will be submitting the challenge make sure to implement this function as it is used in the tests.
     */
    function getLiquidity(address lp) public view returns (uint256) {
        return liquidity[lp];
    }

    /**
     * @notice sends Ether to DEX in exchange for $BAL
     */
    function ethToToken() public payable returns (uint256 tokenOutput) {
        //Should revert if 0 ETH sent
        require(msg.value > 0, "Must send ETH");
        tokenOutput = price(msg.value, ethReserves, tokenReserves);
        token.transfer(msg.sender, tokenOutput);
        ethReserves += msg.value;
        tokenReserves -= tokenOutput;
        //Should emit an event when ethToToken() called
        emit EthToTokenSwap(msg.sender, tokenOutput, msg.value);
        return tokenOutput;
    }

    /**
     * @notice sends $BAL tokens to DEX in exchange for Ether
     */
    function tokenToEth(uint256 tokenInput) public returns (uint256 ethOutput) {
        //Should revert if 0 tokens sent to the DEX
        require(tokenInput > 0, "Must send tokens");
        ethOutput = price(tokenInput, tokenReserves, ethReserves);
        token.transferFrom(msg.sender, address(this), tokenInput);
        (bool success,) = msg.sender.call{value: ethOutput}("");
        require(success, "ETH transfer failed");
        ethReserves -= ethOutput;
        tokenReserves += tokenInput;
        //Should emit event TokenToEthSwap when tokenToEth() called
        emit TokenToEthSwap(msg.sender, tokenInput, ethOutput);
        return ethOutput;
    }

    /**
     * @notice allows deposits of $BAL and $ETH to liquidity pool
     * NOTE: parameter is the msg.value sent with this function call. That amount is used to determine the amount of $BAL needed as well and taken from the depositor.
     * NOTE: user has to make sure to give DEX approval to spend their tokens on their behalf by calling approve function prior to this function call.
     * NOTE: Equal parts of both assets will be removed from the user's wallet with respect to the price outlined by the AMM.
     */
    function deposit() public payable returns (uint256 tokensDeposited) {
        //Should revert if 0 ETH deposited
        require(msg.value > 0, "Must send ETH");
        //tokensDeposited = price(msg.value, ethReserves, tokenReserves);
        // 计算需要存入的代币数量，基于当前ETH和代币储备的比例
        tokensDeposited = (msg.value * tokenReserves) / ethReserves;

        token.transferFrom(msg.sender, address(this), tokensDeposited);
        ethReserves += msg.value;
        tokenReserves += tokensDeposited;
        liquidity[msg.sender] += tokensDeposited;
        totalLiquidity += tokensDeposited;
        uint256 liquidityMinted;
        if (totalLiquidity == 0) {
            liquidityMinted = msg.value;
        } else {
            liquidityMinted = tokensDeposited;
        }
        //Expected event "LiquidityProvided" to be emitted
        emit LiquidityProvided(msg.sender, liquidityMinted, tokensDeposited, msg.value);
        return tokensDeposited;
    }

    /**
     * @notice allows withdrawal of $BAL and $ETH from liquidity pool
     * NOTE: with this current code, the msg caller could end up getting very little back if the liquidity is super low in the pool. I guess they could see that with the UI.
     */
    function withdraw(uint256 amount) public returns (uint256 ethAmount, uint256 tokenAmount) {
        // ethAmount = price(amount, ethReserves, tokenReserves);
        // tokenAmount = price(amount, tokenReserves, ethReserves);

        // 基于流动性占总流动性的比例计算提取的资产数量
        ethAmount = (amount * ethReserves) / totalLiquidity;
        tokenAmount = (amount * tokenReserves) / totalLiquidity;

        ethReserves -= ethAmount;
        tokenReserves -= tokenAmount;
        liquidity[msg.sender] -= amount;
        //Should decrease total liquidity
        totalLiquidity -= amount;
        // 转移ETH给用户
        (bool success,) = msg.sender.call{value: ethAmount}("");
        require(success, "ETH transfer failed");
        // 转移代币给用户
        token.transfer(msg.sender, tokenAmount);
        // Should emit event LiquidityWithdrawn when withdraw() called
        emit LiquidityWithdrawn(msg.sender, amount, ethAmount, tokenAmount);
        // Expected event "LiquidityRemoved" to be emitted
        emit LiquidityRemoved(msg.sender, amount, tokenAmount, ethAmount);
        return (ethAmount, tokenAmount);
    }
}
