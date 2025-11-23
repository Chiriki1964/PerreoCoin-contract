// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

interface IBEP20 {
    function getOwner() external view returns (address);
    function decimals() external view returns (uint8);
    function symbol() external view returns (string memory);
    function name() external view returns (string memory);
    function totalSupply() external view returns (uint256);
    function balanceOf(address account) external view returns (uint256);
    function transfer(address recipient, uint256 amount) external returns (bool);
    function allowance(address owner, address spender) external view returns (uint256);
    function approve(address spender, uint256 amount) external returns (bool);
    function transferFrom(address sender, address recipient, uint256 amount) external returns (bool);
    event Transfer(address indexed from, address indexed to, uint256 value);
    event Approval(address indexed owner, address indexed spender, uint256 value);
}

interface IPancakeRouter {
    function factory() external pure returns (address);
    function WETH() external pure returns (address);
    function addLiquidityETH(
        address token,
        uint256 amountTokenDesired,
        uint256 amountTokenMin,
        uint256 amountETHMin,
        address to,
        uint256 deadline
    ) external payable returns (uint256 amountToken, uint256 amountETH, uint256 liquidity);
    function getAmountsOut(uint256 amountIn, address[] calldata path) external view returns (uint256[] memory amounts);
}

interface IPancakeFactory {
    function createPair(address tokenA, address tokenB) external returns (address pair);
}

contract Context {
    function _msgSender() internal view virtual returns (address) {
        return msg.sender;
    }
}

contract Ownable is Context {
    address private _owner;
    event OwnershipTransferred(address indexed previousOwner, address indexed newOwner);

    constructor() {
        _transferOwnership(_msgSender());
    }

    function owner() public view virtual returns (address) {
        return _owner;
    }

    modifier onlyOwner() {
        require(owner() == _msgSender(), "Ownable: caller is not the owner");
        _;
    }

    function renounceOwnership() public virtual onlyOwner {
        _transferOwnership(address(0));
    }

    function transferOwnership(address newOwner) public virtual onlyOwner {
        require(newOwner != address(0), "Ownable: new owner is the zero address");
        _transferOwnership(newOwner);
    }

    function _transferOwnership(address newOwner) internal virtual {
        address oldOwner = _owner;
        _owner = newOwner;
        emit OwnershipTransferred(oldOwner, newOwner);
    }
}

abstract contract ReentrancyGuard {
    uint256 private constant _NOT_ENTERED = 1;
    uint256 private constant _ENTERED = 2;
    uint256 private _status;

    constructor() {
        _status = _NOT_ENTERED;
    }

    modifier nonReentrant() {
        require(_status != _ENTERED, "ReentrancyGuard: reentrant call");
        _status = _ENTERED;
        _;
        _status = _NOT_ENTERED;
    }
}

contract BEP20 is Context, IBEP20, Ownable {
    mapping(address => uint256) private _balances;
    mapping(address => mapping(address => uint256)) private _allowances;
    uint256 private _totalSupply;
    string private _name;
    string private _symbol;

    constructor(string memory name_, string memory symbol_) {
        _name = name_;
        _symbol = symbol_;
    }

    function getOwner() external view override returns (address) {
        return owner();
    }

    function name() public view override returns (string memory) {
        return _name;
    }

    function symbol() public view override returns (string memory) {
        return _symbol;
    }

    function decimals() public pure override returns (uint8) {
        return 18;
    }

    function totalSupply() public view override returns (uint256) {
        return _totalSupply;
    }

    function balanceOf(address account) public view override returns (uint256) {
        return _balances[account];
    }

    function transfer(address recipient, uint256 amount) public override returns (bool) {
        _transfer(_msgSender(), recipient, amount);
        return true;
    }

    function allowance(address owner, address spender) public view override returns (uint256) {
        return _allowances[owner][spender];
    }

    function approve(address spender, uint256 amount) public override returns (bool) {
        _approve(_msgSender(), spender, amount);
        return true;
    }

    function transferFrom(address sender, address recipient, uint256 amount) public override returns (bool) {
        _transfer(sender, recipient, amount);
        uint256 currentAllowance = _allowances[sender][_msgSender()];
        require(currentAllowance >= amount, "BEP20: transfer amount exceeds allowance");
        unchecked {
            _approve(sender, _msgSender(), currentAllowance - amount);
        }
        return true;
    }

    function _transfer(address sender, address recipient, uint256 amount) internal virtual {
        require(sender != address(0), "BEP20: transfer from the zero address");
        require(recipient != address(0), "BEP20: transfer to the zero address");
        uint256 senderBalance = _balances[sender];
        require(senderBalance >= amount, "BEP20: transfer amount exceeds balance");
        unchecked {
            _balances[sender] = senderBalance - amount;
        }
        _balances[recipient] += amount;
        emit Transfer(sender, recipient, amount);
    }

    function _mint(address account, uint256 amount) internal virtual {
        require(account != address(0), "BEP20: mint to the zero address");
        _totalSupply += amount;
        _balances[account] += amount;
        emit Transfer(address(0), account, amount);
    }

    function _burn(address account, uint256 amount) internal virtual {
        require(account != address(0), "BEP20: burn from the zero address");
        uint256 accountBalance = _balances[account];
        require(accountBalance >= amount, "BEP20: burn amount exceeds balance");
        unchecked {
            _balances[account] = accountBalance - amount;
        }
        _totalSupply -= amount;
        emit Transfer(account, address(0), amount);
    }

    function _approve(address owner, address spender, uint256 amount) internal virtual {
        require(owner != address(0), "BEP20: approve from the zero address");
        require(spender != address(0), "BEP20: approve to the zero address");
        _allowances[owner][spender] = amount;
        emit Approval(owner, spender, amount);
    }
}

contract PerreoCoin is BEP20, ReentrancyGuard {
    uint256 private constant TOTAL_SUPPLY = 1_000_000_000 * 10**18; // 1 billón exacto
    uint256 private constant INITIAL_BURN = 225_000_000 * 10**18;
    uint256 private constant FUTURE_BURN = 225_000_000 * 10**18;
    uint256 private constant ARTIST_SUPPLY = 50_000_000 * 10**18;
    uint256 private constant LIQUIDITY_SUPPLY = 450_000_000 * 10**18;
    uint256 private constant OWNER_SUPPLY = 275_000_000 * 10**18;

    uint256 public ARTIST_LOCK_PERIOD = 180 days;
    uint256 public FUTURE_BURN_TIME = 180 days;
    uint256 public VERIFICATION_WINDOW = 3 days;
    uint256 public EARLY_TAX_PERIOD = 30 days;
    uint256 public COOLDOWN_PERIOD = 5 minutes;

    uint256 public EARLY_SELL_TAX = 10;
    uint256 public NORMAL_TAX = 4;
    
    uint256 public constant MAX_DAILY_PERCENT = 6e16; // 0.06% = $600 diarios
    uint256 public constant MAX_TX_PERCENT = 1e17; // 0.1%
    uint256 public constant MAX_TX_ABSOLUTE = 10_000_000 * 10**18;
    uint256 public constant MAX_WALLET_PERCENT = 3e17; // 0.3% = $3,000 por wallet

    address public MARKETING_WALLET = 0xC3B2132b56FCBF5490110eC07E39dE36f727D6b4;
    address public LIQUIDITY_WALLET = 0x6B0919e8e48525D05aD20aB37F89459b1104c5F8;

    address public immutable PANCAKE_ROUTER;
    address public immutable WBNB;
    address public constant BUSD = 0xe9e7CEA3DedcA5984780Bafc599bD69ADd087D56;
    address public constant PINKLOCK_ADDRESS = 0x407993575c91ce7643a4d4cCACc9A98c36eE1BBE;

    address public pancakePair;

    address public artistWallet;
    address public pendingArtistWallet;
    uint256 public launchTime;
    uint256 public artistLockEndTime;
    uint256 public futureBurnTime;
    uint256 public verificationDeadline;
    bool public ownershipRenounced;
    bool public tradingPaused;
    bool public isLaunched;
    bool private pairInitialized;

    struct DailyLimits {
        uint256 bought;
        uint256 sold;
        uint256 lastTradeDay;
        uint256 lastTradeTime;
    }

    mapping(address => DailyLimits) public dailyLimits;
    mapping(address => bool) public isExcludedFromFee;
    mapping(address => uint256) public walletTotalBought;

    event ArtistPending(address indexed wallet);
    event ArtistVerified(address indexed wallet, uint256 lockUntil);
    event TokensBurned(uint256 amount);
    event OwnershipRenounced();
    event LiquidityAdded(uint256 tokenAmount, uint256 ethAmount);
    event TradingPaused(bool paused);
    event EmergencyWithdraw(address token, uint256 amount);
    event TaxApplied(address indexed from, address indexed to, uint256 amount, uint256 taxAmount);
    event DailyLimitExceeded(address indexed user, uint256 amount, uint256 limit);
    event WalletLimitExceeded(address indexed user, uint256 amount, uint256 limit);
    event Launched(uint256 timestamp);
    event PairInitialized(address pair);

    modifier notRenounced() {
        require(!ownershipRenounced, "Contract renounced");
        _;
    }

    modifier onlyVerifiedArtist() {
        require(msg.sender == artistWallet, "Not verified artist");
        require(block.timestamp >= artistLockEndTime, "Artist locked");
        _;
    }

    constructor() BEP20("Perreo Coin", "PERREO") {
        // Configurar direcciones inmutables
        PANCAKE_ROUTER = 0x10ED43C718714eb63d5aA57B78B54704E256024E;
        WBNB = 0xbb4CdB9CBd36B01bD1cBaEBF2De08d9173bc095c;
        
        // DISTRIBUCIÓN CORRECTA - 1 BILLÓN EXACTO
        // Mint total primero
        _mint(msg.sender, OWNER_SUPPLY + INITIAL_BURN); // 275M + 225M = 500M
        _mint(LIQUIDITY_WALLET, LIQUIDITY_SUPPLY); // Liquidity - 450M
        _mint(address(this), ARTIST_SUPPLY + FUTURE_BURN); // Artist + Future Burn - 50M + 225M = 275M
        
        futureBurnTime = block.timestamp + FUTURE_BURN_TIME;
        
        // Configurar wallets exemptas
        _setupExemptWallets();
        
        // Quema inicial CORRECTA - de los tokens que te pertenecen
        _burn(msg.sender, INITIAL_BURN);
    }

    function _setupExemptWallets() private {
        isExcludedFromFee[msg.sender] = true;
        isExcludedFromFee[address(this)] = true;
        isExcludedFromFee[MARKETING_WALLET] = true;
        isExcludedFromFee[LIQUIDITY_WALLET] = true;
        isExcludedFromFee[PINKLOCK_ADDRESS] = true;
    }

    function initializePair() external onlyOwner {
        require(!pairInitialized, "Pair already initialized");
        require(pancakePair == address(0), "Pair already set");
        
        pancakePair = IPancakeFactory(IPancakeRouter(PANCAKE_ROUTER).factory())
            .createPair(address(this), WBNB);
        
        pairInitialized = true;
        emit PairInitialized(pancakePair);
    }

    function getDailyLimit() public view returns (uint256) {
        return (totalSupply() * MAX_DAILY_PERCENT) / (100 * 10**18);
    }

    function getTxLimit() public view returns (uint256) {
        uint256 txLimit = (totalSupply() * MAX_TX_PERCENT) / (100 * 10**18);
        return txLimit < MAX_TX_ABSOLUTE ? txLimit : MAX_TX_ABSOLUTE;
    }

    function getWalletLimit() public view returns (uint256) {
        return (totalSupply() * MAX_WALLET_PERCENT) / (100 * 10**18);
    }

    function launch() external onlyOwner notRenounced {
        require(!isLaunched, "Already launched");
        require(pairInitialized, "Pair not initialized");
        isLaunched = true;
        launchTime = block.timestamp;
        emit Launched(block.timestamp);
    }

    function executeFutureBurn() external onlyOwner nonReentrant {
        require(block.timestamp >= futureBurnTime, "Too early");
        require(balanceOf(address(this)) >= FUTURE_BURN, "Insufficient balance");
        _burn(address(this), FUTURE_BURN);
        emit TokensBurned(FUTURE_BURN);
    }

    function proposeArtistWallet(address wallet) external onlyOwner notRenounced {
        pendingArtistWallet = wallet;
        verificationDeadline = block.timestamp + VERIFICATION_WINDOW;
        emit ArtistPending(wallet);
    }

    function verifyArtistWallet() external nonReentrant {
        require(msg.sender == pendingArtistWallet, "Not pending artist");
        require(block.timestamp <= verificationDeadline, "Verification expired");
        artistWallet = pendingArtistWallet;
        artistLockEndTime = block.timestamp + ARTIST_LOCK_PERIOD;
        isExcludedFromFee[artistWallet] = true;
        emit ArtistVerified(artistWallet, artistLockEndTime);
    }

    function claimArtistTokens() external onlyVerifiedArtist nonReentrant {
        require(balanceOf(address(this)) >= ARTIST_SUPPLY, "Not enough tokens for artist");
        _transfer(address(this), artistWallet, ARTIST_SUPPLY);
    }

    function renounceOwnership() public override onlyOwner {
        ownershipRenounced = true;
        emit OwnershipRenounced();
        super.renounceOwnership();
    }

    function setTradingPause(bool paused) external onlyOwner notRenounced {
        tradingPaused = paused;
        emit TradingPaused(paused);
    }

    function updateEarlySellTax(uint256 newEarlyTax) external onlyOwner {
        require(newEarlyTax <= 10, "Fee cannot exceed 10%");
        EARLY_SELL_TAX = newEarlyTax;
    }

    function updateNormalTax(uint256 newNormalTax) external onlyOwner {
        require(newNormalTax <= 10, "Fee cannot exceed 10%");
        NORMAL_TAX = newNormalTax;
    }

    function updateCooldownPeriod(uint256 newCooldown) external onlyOwner {
        require(newCooldown <= 24 hours, "Too long cooldown");
        COOLDOWN_PERIOD = newCooldown;
    }

    function updateVerificationWindow(uint256 newWindow) external onlyOwner {
        require(newWindow > 0 && newWindow <= 30 days, "Invalid verification window");
        VERIFICATION_WINDOW = newWindow;
    }

    function updateEarlyTaxPeriod(uint256 newEarlyTaxPeriod) external onlyOwner {
        EARLY_TAX_PERIOD = newEarlyTaxPeriod;
    }

    function updateArtistLockPeriod(uint256 newLockPeriod) external onlyOwner {
        ARTIST_LOCK_PERIOD = newLockPeriod;
    }

    function updateFutureBurnTime(uint256 newFutureBurnTime) external onlyOwner {
        FUTURE_BURN_TIME = newFutureBurnTime;
    }

    function updateMarketingWallet(address newWallet) external onlyOwner {
        require(newWallet != address(0), "Zero address not allowed");
        MARKETING_WALLET = newWallet;
        isExcludedFromFee[newWallet] = true;
    }

    function updateLiquidityWallet(address newWallet) external onlyOwner {
        require(newWallet != address(0), "Zero address not allowed");
        LIQUIDITY_WALLET = newWallet;
        isExcludedFromFee[newWallet] = true;
    }

    function setExcludedFromFee(address account, bool excluded) external onlyOwner notRenounced {
        isExcludedFromFee[account] = excluded;
    }

    function emergencyWithdraw(address token) external onlyOwner nonReentrant {
        require(tradingPaused, "Only in emergency");
        uint256 balance = IBEP20(token).balanceOf(address(this));
        IBEP20(token).transfer(owner(), balance);
        emit EmergencyWithdraw(token, balance);
    }

    function _getTokenValueInUSD(uint256 tokenAmount) internal view returns (uint256) {
        if (pancakePair == address(0)) return 0;
        address[] memory path = new address[](3);
        path[0] = address(this);
        path[1] = WBNB;
        path[2] = BUSD;
        try IPancakeRouter(PANCAKE_ROUTER).getAmountsOut(tokenAmount, path) returns (uint256[] memory amounts) {
            if (amounts.length < 3 || amounts[2] == 0) return 0;
            return amounts[2];
        } catch {
            return 0;
        }
    }

    function _transfer(address sender, address recipient, uint256 amount) internal override nonReentrant {
        require(sender != address(0), "BEP20: transfer from the zero address");
        require(recipient != address(0), "BEP20: transfer to the zero address");
        require(isLaunched || isExcludedFromFee[sender], "Trading not started");
        require(!tradingPaused, "Trading is paused");

        uint256 senderBalance = balanceOf(sender);
        require(senderBalance >= amount, "BEP20: transfer amount exceeds balance");

        if (!isExcludedFromFee[sender] && !isExcludedFromFee[recipient]) {
            require(amount <= getTxLimit(), "Exceeds max transaction limit");
        }

        uint256 taxAmount = 0;

        if (!isExcludedFromFee[sender] && !isExcludedFromFee[recipient]) {
            bool isSell = recipient == pancakePair;
            bool isBuy = sender == pancakePair;

            if (isBuy) {
                uint256 walletLimit = getWalletLimit();
                require(walletTotalBought[recipient] + amount <= walletLimit, "Exceeds wallet limit");
                walletTotalBought[recipient] += amount;
            }

            if (isSell) {
                if (block.timestamp < launchTime + EARLY_TAX_PERIOD) {
                    taxAmount = (amount * EARLY_SELL_TAX) / 100;
                } else {
                    taxAmount = (amount * NORMAL_TAX) / 100;
                }
            } else if (isBuy) {
                taxAmount = (amount * NORMAL_TAX) / 100;
            }

            if (isBuy || isSell) {
                address userAddress = isBuy ? recipient : sender;
                uint256 currentDay = block.timestamp / 1 days;
                DailyLimits storage userLimits = dailyLimits[userAddress];

                if (userLimits.lastTradeDay != currentDay) {
                    userLimits.bought = 0;
                    userLimits.sold = 0;
                    userLimits.lastTradeDay = currentDay;
                }

                uint256 dailyLimit = getDailyLimit();

                if (isBuy) {
                    require(userLimits.bought + amount <= dailyLimit, "Exceeds daily buy limit");
                    userLimits.bought += amount;
                } else if (isSell) {
                    require(userLimits.sold + amount <= dailyLimit, "Exceeds daily sell limit");
                    userLimits.sold += amount;
                }

                require(block.timestamp >= userLimits.lastTradeTime + COOLDOWN_PERIOD, "Cooldown period not passed");
                userLimits.lastTradeTime = block.timestamp;
            }
        }

        if (taxAmount > 0) {
            uint256 marketingAmount = (taxAmount * 4) / 6;
            uint256 liquidityAmount = (taxAmount * 2) / 6;

            super._transfer(sender, recipient, amount - taxAmount);
            super._transfer(sender, MARKETING_WALLET, marketingAmount);
            super._transfer(sender, LIQUIDITY_WALLET, liquidityAmount);

            emit TaxApplied(sender, recipient, amount, taxAmount);
        } else {
            super._transfer(sender, recipient, amount);
        }
    }

    function getRemainingWalletLimit(address wallet) public view returns (uint256) {
        uint256 walletLimit = getWalletLimit();
        if (walletTotalBought[wallet] >= walletLimit) {
            return 0;
        }
        return walletLimit - walletTotalBought[wallet];
    }

    function getRemainingDailyBuyLimit(address wallet) public view returns (uint256) {
        uint256 currentDay = block.timestamp / 1 days;
        DailyLimits memory userLimits = dailyLimits[wallet];
        
        if (userLimits.lastTradeDay != currentDay) {
            return getDailyLimit();
        }
        
        uint256 dailyLimit = getDailyLimit();
        if (userLimits.bought >= dailyLimit) {
            return 0;
        }
        return dailyLimit - userLimits.bought;
    }

    function getRemainingDailySellLimit(address wallet) public view returns (uint256) {
        uint256 currentDay = block.timestamp / 1 days;
        DailyLimits memory userLimits = dailyLimits[wallet];
        
        if (userLimits.lastTradeDay != currentDay) {
            return getDailyLimit();
        }
        
        uint256 dailyLimit = getDailyLimit();
        if (userLimits.sold >= dailyLimit) {
            return 0;
        }
        return dailyLimit - userLimits.sold;
    }

    receive() external payable {}
}