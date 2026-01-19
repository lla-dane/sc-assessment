pragma solidity 0.7.0;

import "./IERC20.sol";
import "./IMintableToken.sol";
import "./IDividends.sol";
import "./SafeMath.sol";

contract Token is IERC20, IMintableToken, IDividends {
  // ------------------------------------------ //
  // ----- BEGIN: DO NOT EDIT THIS SECTION ---- //
  // ------------------------------------------ //
  using SafeMath for uint256;
  uint256 public totalSupply;
  uint256 public decimals = 18;
  string public name = "Test token";
  string public symbol = "TEST";
  mapping (address => uint256) public balanceOf;
  // ------------------------------------------ //
  // ----- END: DO NOT EDIT THIS SECTION ------ //  
  // ------------------------------------------ //

    mapping(address => mapping(address => uint256)) private _allowances;
    mapping(address => uint256) private _unclaimedDividends;
    address[] private holders;
    mapping(address => uint256) private holderIndex;

    // holder for internal acct management
    function _updateHolder(address account) internal {
        if (account == address(0)) return;

        uint256 bal = balanceOf[account];
        uint256 idx = holderIndex[account];

        if (bal > 0 && idx == 0) {
            holders.push(account);
            holderIndex[account] = holders.length;
        } else if (bal == 0 && idx > 0) {
            uint256 indexToRemove = idx - 1;
            uint256 lastIndex = holders.length - 1;

            if (indexToRemove != lastIndex) {
                address lastHolder = holders[lastIndex];
                holders[indexToRemove] = lastHolder;
                holderIndex[lastHolder] = idx;
            }

            holders.pop();
            delete holderIndex[account];
        }
    }

  // IERC20

  function transfer(
        address to,
        uint256 value
    ) external override returns (bool) {
        require(to != address(0), "transfer to zero address");
        require(balanceOf[msg.sender] >= value, "insufficient balance");

        balanceOf[msg.sender] = balanceOf[msg.sender].sub(value);
        balanceOf[to] = balanceOf[to].add(value);

        _updateHolder(msg.sender);
        _updateHolder(to);

        return true;
    }

    function approve(
        address spender,
        uint256 value
    ) external override returns (bool) {
        _allowances[msg.sender][spender] = value;
        return true;
    }

    function transferFrom(
        address from,
        address to,
        uint256 value
    ) external override returns (bool) {
        require(to != address(0), "transfer to zero address");
        require(balanceOf[from] >= value, "insufficient balance");
        require(_allowances[from][msg.sender] >= value, "allowance exceeded");

        _allowances[from][msg.sender] = _allowances[from][msg.sender].sub(
            value
        );
        balanceOf[from] = balanceOf[from].sub(value);
        balanceOf[to] = balanceOf[to].add(value);

        _updateHolder(from);
        _updateHolder(to);

        return true;
    }

    function allowance(
        address owner,
        address spender
    ) external view override returns (uint256) {
        return _allowances[owner][spender];
    }

  // IMintableToken

    function mint() external payable override {
        require(msg.value > 0, "must mint positive amount");

        balanceOf[msg.sender] = balanceOf[msg.sender].add(msg.value);
        totalSupply = totalSupply.add(msg.value);

        _updateHolder(msg.sender);
    }

    function burn(address payable dest) external override {
        uint256 amount = balanceOf[msg.sender];
        require(amount > 0, "nothing to burn");

        balanceOf[msg.sender] = 0;
        totalSupply = totalSupply.sub(amount);

        _updateHolder(msg.sender);

        dest.transfer(amount);
    }

  // IDividends

    function getNumTokenHolders() external view override returns (uint256) {
        return holders.length;
    }

    function getTokenHolder(
        uint256 index
    ) external view override returns (address) {
        if (index == 0 || index > holders.length) {
            return address(0);
        }
        return holders[index - 1];
    }

    function recordDividend() external payable override {
        require(msg.value > 0, "dividend must be > 0");
        require(totalSupply > 0, "no total supply");

        uint256 amount = msg.value;

        // loop through all current holders and assign their share
        for (uint256 i = 0; i < holders.length; i++) {
            address holder = holders[i];
            uint256 bal = balanceOf[holder];

            // should always be > 0, but for safety
            if (bal > 0) {
                uint256 share = amount.mul(bal).div(totalSupply);
                _unclaimedDividends[holder] = _unclaimedDividends[holder].add(
                    share
                );
            }
        }
    }

    function getWithdrawableDividend(
        address payee
    ) external view override returns (uint256) {
        return _unclaimedDividends[payee];
    }

    function withdrawDividend(address payable dest) external override {
        uint256 payout = _unclaimedDividends[msg.sender];
        require(payout > 0, "no dividend to withdraw");

        _unclaimedDividends[msg.sender] = 0;
        dest.transfer(payout);
    }
}
