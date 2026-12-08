// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {VaultYieldSettlementLibrary} from "../libraries/VaultYieldSettlementLibrary.sol";
import {VaultTransferLibrary} from "../libraries/VaultTransferLibrary.sol";
import {VaultCollateralLibrary} from "../libraries/VaultCollateralLibrary.sol";
import {SignedExecutionPricing} from "../oracle/SignedExecutionPricing.sol";
import {SignedSettlementLibrary} from "../libraries/SignedSettlementLibrary.sol";
import {SignedQuoteErrors} from "../libraries/SignedQuoteErrors.sol";

import {IVersioned} from "../interfaces/IVersioned.sol";

// =============================================================================
// IMPORTS - OpenZeppelin security and features
// =============================================================================

import {ReentrancyGuardUpgradeable} from "@openzeppelin/contracts-upgradeable/utils/ReentrancyGuardUpgradeable.sol";
import {AccessControlUpgradeable} from "@openzeppelin/contracts-upgradeable/access/AccessControlUpgradeable.sol";
import {PausableUpgradeable} from "@openzeppelin/contracts-upgradeable/utils/PausableUpgradeable.sol";
import {Initializable} from "@openzeppelin/contracts-upgradeable/proxy/utils/Initializable.sol";
import {SecureUpgradeable} from "./SecureUpgradeable.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {CommonErrorLibrary} from "../libraries/CommonErrorLibrary.sol";
import {CommonValidationLibrary} from "../libraries/CommonValidationLibrary.sol";
import {VaultErrorLibrary} from "../libraries/VaultErrorLibrary.sol";
import {HedgerPoolErrorLibrary} from "../libraries/HedgerPoolErrorLibrary.sol";

// Internal interfaces of the Quantillon protocol
import {IQEUROToken} from "../interfaces/IQEUROToken.sol";
import {IOracle} from "../interfaces/IOracle.sol";
import {IHedgerPool} from "../interfaces/IHedgerPool.sol";
import {IUserPool} from "../interfaces/IUserPool.sol";
import {IExternalStakingVault} from "../interfaces/IExternalStakingVault.sol";
import {IStQEUROFactory} from "../interfaces/IStQEUROFactory.sol";
import {IstQEURO} from "../interfaces/IstQEURO.sol";
import {FeeCollector} from "./FeeCollector.sol";
import {IExecutionPricing} from "../interfaces/IExecutionPricing.sol";
import {ExecutionPricingLibrary} from "../libraries/ExecutionPricingLibrary.sol";
import {VaultMath} from "../libraries/VaultMath.sol";
import {StakingYieldLibrary} from "../libraries/StakingYieldLibrary.sol";
import {TreasuryRecoveryLibrary} from "../libraries/TreasuryRecoveryLibrary.sol";
import {FlashLoanProtectionLibrary} from "../libraries/FlashLoanProtectionLibrary.sol";
import {PriceValidationLibrary} from "../libraries/PriceValidationLibrary.sol";

/**
 * @title QuantillonVault
 * @notice Main vault managing QEURO minting against USDC collateral
 * 
 * @dev Main characteristics:
 *      - Simple USDC to QEURO swap mechanism
 *      - USDC as input for QEURO minting
 *      - Real-time EUR/USD price oracle integration
 *      - Dynamic fee structure for protocol sustainability
 *      - Emergency pause mechanism for crisis situations
 *      - Upgradeable via UUPS pattern
 * 
 * @dev Minting mechanics:
 *      - Users swap USDC for QEURO
 *      - QEURO is minted based on EUR/USD exchange rate
 *      - Minting fees charged for protocol revenue
 *      - Simple 1:1 exchange with price conversion
 *      - Price deviation protection prevents flash loan manipulation
 *      - Block-based validation ensures price freshness
 * 
 * @dev Redemption mechanics:
 *      - Users can redeem QEURO back to USDC
 *      - Redemption based on current EUR/USD exchange rate
 *      - Protocol fees charged on redemptions
 *      - USDC returned to user after fee deduction
 *      - Same price deviation protection as minting
 *      - Consistent security across all operations
 * 
 * @dev Risk management:
 *      - Real-time price monitoring
 *      - Emergency pause capabilities
 *      - Slippage protection on swaps
 *      - Flash loan attack prevention via price deviation checks
 *      - Block-based price manipulation detection
 *      - Comprehensive oracle validation and fallback mechanisms
 * 
 * @dev Fee structure:
 *      - Minting fees for creating QEURO
 *      - Redemption fees for converting QEURO back to USDC
 *      - Dynamic fee adjustment based on market conditions
 * 
 * @dev Security features:
 *      - Role-based access control for all critical operations
 *      - Reentrancy protection for all external calls
 *      - Emergency pause mechanism for crisis situations
 *      - Upgradeable architecture for future improvements
 *      - Secure collateral management
 *      - Oracle price validation
 *      - Flash loan protection through price deviation checks
 *      - Block-based price update validation
 *      - Comprehensive price manipulation attack prevention
 * 
 * @dev Integration points:
 *      - QEURO token for minting and burning
 *      - USDC for collateral deposits and withdrawals
 *      - Chainlink oracle for EUR/USD price feeds
 *      - Vault math library for precise calculations
 * 
 * @author Quantillon Protocol - Nicolas Bellengé - @chewbaccoin
 * @custom:security-contact team@quantillon.money
 */
contract QuantillonVault is 
    Initializable,
    ReentrancyGuardUpgradeable,    // Reentrancy protection
    AccessControlUpgradeable,      // Role management
    PausableUpgradeable,          // Emergency pause
    SecureUpgradeable,             // Secure upgrade pattern
    IVersioned
{

    /**
     * @notice Returns the semantic version of this implementation.
     * @dev Pure getter (no storage slot) read through the proxy, so it reflects the deployed
     *      implementation. Bump per semver on any change; enforced by `make check-version-bump`.
     *      See deployments/{chainId}/versions.json for the deployed impl/commit provenance.
     * @return Semantic version string (e.g. "1.1.0").
     * @custom:security No security implications - returns a compile-time constant.
     * @custom:validation No input validation required.
     * @custom:state-changes None - pure function.
     * @custom:events None.
     * @custom:errors None.
     * @custom:reentrancy Not applicable - pure function.
     * @custom:access Public - anyone can read the version.
     * @custom:oracle No oracle dependencies.
     */
    function version() external pure virtual override returns (string memory) {
        return "1.6.0";
    }
    using SafeERC20 for IERC20;
    using VaultMath for uint256;   // Precise math operations

    /// @notice Collateralization is below the minimum required to mint.
    /// @dev Included in the vault ABI for errors propagated by its linked pricing library.
    error InsufficientCollateralization();

    /// @notice Minting requires available liquidity from an active hedger.
    /// @dev Included in the vault ABI for errors propagated by its linked pricing library.
    error NoActiveHedgerLiquidity();

    // =============================================================================
    // CONSTANTS - Roles and identifiers
    // =============================================================================
    
    /// @notice Role for governance operations (parameter updates, emergency actions)
    /// @dev keccak256 hash avoids role collisions with other contracts
    /// @dev Should be assigned to governance multisig or DAO
    bytes32 public constant GOVERNANCE_ROLE = keccak256("GOVERNANCE_ROLE");
    

    
    /// @notice Role for emergency operations (pause)
    /// @dev keccak256 hash avoids role collisions with other contracts
    /// @dev Should be assigned to emergency multisig
    bytes32 public constant EMERGENCY_ROLE = keccak256("EMERGENCY_ROLE");
    
    /// @notice Role for vault operators (UserPool) to trigger Aave deployments
    /// @dev keccak256 hash avoids role collisions with other contracts
    /// @dev Should be assigned to UserPool contract
    bytes32 public constant VAULT_OPERATOR_ROLE = keccak256("VAULT_OPERATOR_ROLE");

    /// @notice Role allowed to credit harvested user yield into stQEURO vaults.
    bytes32 public constant YIELD_DISTRIBUTOR_ROLE = keccak256("YIELD_DISTRIBUTOR_ROLE");
    


    // =============================================================================
    // CONSTANTS - Emergency and security parameters
    // =============================================================================
    
    /// @notice Maximum allowed price deviation between consecutive price updates (in basis points)
    /// @dev Prevents flash loan price manipulation attacks
    /// @dev 200 basis points = 2% maximum deviation
    uint256 private constant MAX_PRICE_DEVIATION = 200; // 2%
    
    /// @notice Minimum number of blocks required between price updates for deviation checks
    /// @dev Prevents manipulation within the same block
    uint256 private constant MIN_BLOCKS_BETWEEN_UPDATES = 1;
    
    // Collateralization ratio constants
    // Fixes Slither ID-31-34: Replace magic numbers with named constants
    uint256 private constant MIN_COLLATERALIZATION_RATIO_FOR_MINTING = 105e18; // 105.000000% (18 decimals)
    uint256 private constant CRITICAL_COLLATERALIZATION_RATIO_BPS = 10100; // 101.000000% (basis points)
    uint256 private constant MIN_ALLOWED_COLLATERALIZATION_RATIO = 101e18; // 101.000000% - minimum allowed value (18 decimals)
    uint256 private constant MIN_ALLOWED_CRITICAL_RATIO = 100e18; // 100.000000% - minimum allowed critical ratio (18 decimals)

    /// @dev QEURO supply at or below 1e-6 QEURO is unredeemable rounding dust and is treated as
    ///      empty only by pre-operation status checks. Projected mint collateralization still uses
    ///      the full raw supply, so this tolerance cannot bypass the post-mint 105% floor. Keep this
    ///      boundary aligned with HedgerPool.QEURO_DUST_THRESHOLD.
    uint256 private constant QEURO_DUST_THRESHOLD = 1e12;


    // =============================================================================
    // STATE VARIABLES - External contracts and configuration
    // =============================================================================
    
    /// @notice QEURO token contract for minting and burning
    /// @dev Used for all QEURO minting and burning operations
    /// @dev Should be the official QEURO token contract
    IQEUROToken public qeuro;
    
    /// @notice USDC token used as collateral
    /// @dev Used for all collateral deposits, withdrawals, and fee payments
    /// @dev Should be the official USDC contract on the target network
    IERC20 public usdc;
    
    /// @notice Oracle contract for EUR/USD price feeds (Chainlink or Stork via router)
    /// @dev Provides real-time EUR/USD exchange rates for minting and redemption
    /// @dev Used for price calculations in swap operations
    IOracle public oracle;

    /// @notice HedgerPool contract for collateralization checks
    /// @dev Used to verify protocol has sufficient hedging positions before minting QEURO
    /// @dev Ensures protocol is properly collateralized by hedgers
    IHedgerPool public hedgerPool;
    
    /// @notice UserPool contract for user deposit tracking
    /// @dev Used to get total user deposits for collateralization ratio calculations
    /// @dev Required for accurate protocol collateralization assessment
    IUserPool public userPool;

    /// @notice Treasury address for ETH recovery
    /// @dev SECURITY: Only this address can receive ETH from recoverETH function
    address public treasury;
    
    /// @notice Fee collector contract for protocol fees
    /// @dev Centralized fee collection and distribution
    address public feeCollector;

    /// @notice USDC balance before flash loan check (used by flashLoanProtection modifier)
    uint256 private _flashLoanBalanceBefore;

    /// @notice Default vault id used for automatic deployment after minting.
    uint256 public defaultStakingVaultId;

    /// @notice Total principal deployed across all external staking vaults.
    uint256 public totalUsdcInExternalVaults;

    /// @notice External staking vault adapter by vault id.
    mapping(uint256 => IExternalStakingVault) private stakingVaultAdapterById;

    /// @notice Tracked principal deployed to each external staking vault.
    mapping(uint256 => uint256) private principalUsdcByVaultId;

    /// @notice Active flag for configured external staking vault ids.
    mapping(uint256 => bool) private stakingVaultActiveById;

    /// @notice Ordered list of active vault ids used for redemption liquidity sourcing.
    uint256[] private redemptionPriorityVaultIds;

    /// @notice stQEURO factory used to register this vault's staking token.
    address public stQEUROFactory;

    /// @notice stQEURO token address registered per vault id.
    mapping(uint256 => address) public stQEUROTokenByVaultId;

    struct LiquidationCommitParams {
        address redeemer;
        uint256 qeuroAmount;
        uint256 totalSupply;
        uint256 usdcPayout;
        uint256 netUsdcPayout;
        uint256 fee;
        uint256 collateralizationRatioBps;
        uint256 eurUsdPrice;
        bool isValidPrice;
        bool isPremium;
        uint256 externalWithdrawalAmount;
    }

    // Protocol parameters (configurable by governance)
    
    /// @notice Protocol fee charged on minting QEURO
    /// @dev Fee denominated in 1e18 precision — 1e16 = 1%, 1e18 = 100% (NOT basis points)
    /// @dev Revenue source for the protocol
    uint256 public mintFee;

    /// @notice Protocol fee charged on redeeming QEURO
    /// @dev Fee denominated in 1e18 precision — 1e16 = 1%, 1e18 = 100% (NOT basis points)
    /// @dev Revenue source for the protocol
    uint256 public redemptionFee;

    /// @notice Share of protocol fees routed to HedgerPool reward reserve (1e18 = 100%)
    uint256 public hedgerRewardFeeSplit;

    /// @notice Maximum value allowed for hedgerRewardFeeSplit
    uint256 private constant MAX_HEDGER_REWARD_FEE_SPLIT = 1e18;

    // TAKES_FEES_DURING_LIQUIDATION was a named constant for the immutable value `true`.
    //         Replaced with inline logic throughout to remove the misleading implication
    //         that this value is configurable by governance.

    // Collateralization parameters (configurable by governance)
    
    /// @notice Minimum collateralization ratio required for minting QEURO (in 1e18 precision, NOT basis points)
    /// @dev Example: 105000000000000000000 = 105% collateralization ratio required for minting
    /// @dev When protocol collateralization >= this threshold, minting is allowed
    /// @dev When protocol collateralization < this threshold, minting is halted
    /// @dev Can be updated by governance to adjust protocol risk parameters
    /// @dev Stored in 18 decimals format (e.g., 105000000000000000000 = 105.000000%)
    uint256 public minCollateralizationRatioForMinting;
    
    /// @notice Critical collateralization ratio that triggers liquidation (in 18 decimals)
    /// @dev Example: 101000000000000000000 = 101.000000% collateralization ratio triggers liquidation
    /// @dev When protocol collateralization < this threshold, hedgers start being liquidated
    /// @dev Emergency threshold to protect protocol solvency
    /// @dev Can be updated by governance to adjust liquidation triggers
    /// @dev Stored in 18 decimals format (e.g., 101000000000000000000 = 101.000000%)
    uint256 public criticalCollateralizationRatio;

    // Global vault state
    
    /// @notice Total USDC held in the vault
    /// @dev Used for vault analytics and risk management
    uint256 public totalUsdcHeld;
    
    /// @notice Total QEURO in circulation (minted by this vault)
    uint256 public totalMinted;

    // Price tracking for flash loan protection
    
    /// @notice Last valid EUR/USD price used in operations
    /// @dev Used for price deviation checks to prevent manipulation
    uint256 private lastValidEurUsdPrice;
    
    /// @notice Block number of the last price update
    /// @dev Used to ensure minimum blocks between updates for deviation checks
    uint256 private lastPriceUpdateBlock;

    /// @notice Dev mode flag to disable price caching requirements
    /// @dev When enabled, price deviation checks and caching requirements are skipped (dev/testing only)
    bool public devModeEnabled;

    /// @notice Minimum delay before a proposed dev-mode change takes effect
    uint256 private constant DEV_MODE_DELAY = 48 hours;

    /// @notice Pending dev-mode value awaiting the timelock delay
    bool public pendingDevMode;

    /// @notice Timestamp at which pendingDevMode may be applied (0 = no pending proposal)
    /// @dev Deadline in seconds, compared against block.timestamp.
    uint256 public devModePendingAt;

    // =============================================================================
    // EVENTS - Events for tracking and monitoring
    // =============================================================================
    
    /// @notice Emitted when QEURO is minted
    event QEUROminted(
        address indexed user, 
        uint256 usdcAmount, 
        uint256 qeuroAmount
    );
    
    /// @notice Emitted when QEURO is redeemed
    event QEURORedeemed(
        address indexed user, 
        uint256 qeuroAmount, 
        uint256 usdcAmount
    );
    
    /// @notice Emitted when QEURO is redeemed in liquidation mode (pro-rata)
    /// @param user Address of the user redeeming QEURO
    /// @param qeuroAmount Amount of QEURO redeemed (18 decimals)
    /// @param usdcPayout Amount of USDC received (6 decimals)
    /// @param collateralizationRatioBps Protocol CR at redemption time (basis points)
    /// @param isPremium True if user received more than fair value (CR > 100%)
    event LiquidationRedeemed(
        address indexed user,
        uint256 qeuroAmount,
        uint256 usdcPayout,
        uint256 collateralizationRatioBps,
        bool isPremium
    );
    
    /// @notice Emitted when hedger deposits USDC to vault for unified liquidity
    /// @param hedgerPool Address of the HedgerPool contract that made the deposit
    /// @param usdcAmount Amount of USDC deposited (6 decimals)
    /// @param totalUsdcHeld New total USDC held in vault after deposit (6 decimals)
    event HedgerDepositAdded(
        address indexed hedgerPool,
        uint256 usdcAmount,
        uint256 totalUsdcHeld
    );
    
    /// @notice Emitted when hedger withdraws USDC from vault
    /// @param hedger Address of the hedger receiving the USDC
    /// @param usdcAmount Amount of USDC withdrawn (6 decimals)
    /// @param totalUsdcHeld New total USDC held in vault after withdrawal (6 decimals)
    event HedgerDepositWithdrawn(
        address indexed hedger,
        uint256 usdcAmount,
        uint256 totalUsdcHeld
    );
    
    /// @notice Emitted when parameters are changed
    /// @dev OPTIMIZED: Indexed parameter type for efficient filtering
    event ParametersUpdated(
        string indexed parameterType,
        uint256 mintFee, 
        uint256 redemptionFee
    );
    
    /// @notice Emitted when price deviation protection is triggered
    /// @dev Helps monitor potential flash loan attacks
    
    /// @notice Emitted when collateralization thresholds are updated by governance
    /// @param minCollateralizationRatioForMinting New minimum collateralization ratio for minting (in 18 decimals)
    /// @param criticalCollateralizationRatio New critical collateralization ratio for liquidation (in 18 decimals)
    /// @param caller Address of the governance role holder who updated the thresholds
    event CollateralizationThresholdsUpdated(
        uint256 indexed minCollateralizationRatioForMinting,
        uint256 indexed criticalCollateralizationRatio,
        address indexed caller
    );
    
    event PriceDeviationDetected(
        uint256 currentPrice,
        uint256 lastValidPrice,
        uint256 deviationBps,
        uint256 blockNumber
    );
    
    /// @notice Emitted when price cache is manually updated by governance
    /// @param oldPrice Previous cached price
    /// @param newPrice New cached price
    /// @param blockNumber Block number when cache was updated
    event PriceCacheUpdated(
        uint256 oldPrice,
        uint256 newPrice,
        uint256 blockNumber
    );

    /// @notice Emitted when dev mode is toggled
    /// @param enabled Whether dev mode is enabled or disabled
    /// @param caller Address that triggered the toggle
    event DevModeToggled(bool enabled, address indexed caller);

    /// @notice Emitted when a dev-mode change is proposed
    /// @param pending The proposed dev-mode value
    /// @param activatesAt Timestamp at which the change can be applied
    event DevModeProposed(bool pending, uint256 activatesAt);

    /// @notice Emitted when an external staking vault adapter is configured.
    event StakingVaultConfigured(uint256 indexed vaultId, address indexed adapter, bool active);
    event ExternalVaultLossRealized(uint256 indexed vaultId, uint256 previousPrincipal, uint256 currentUnderlying);
    event DefaultStakingVaultUpdated(uint256 indexed previousVaultId, uint256 indexed newVaultId);
    event RedemptionPriorityUpdated(uint256[] vaultIds);
    event StQEURORegistered(
        address indexed factory,
        uint256 indexed vaultId,
        address indexed stQEUROToken,
        string vaultName
    );

    event UsdcDeployedToExternalVault(uint256 indexed vaultId, uint256 indexed usdcAmount, uint256 principalInVault);

    /// @notice Emitted when harvested external-vault yield is distributed across hedger/user/treasury.
    /// @param vaultId Vault id whose yield was distributed
    /// @param realizedYield Total USDC yield realized from the adapter (6 decimals)
    /// @param hedgerShare USDC routed to the hedger funding recipient (6 decimals)
    /// @param userShare USDC credited into the stQEURO vault as QEURO backing (6 decimals)
    /// @param treasuryShare USDC routed to the treasury (6 decimals)
    event VaultYieldDistributed(
        uint256 indexed vaultId,
        uint256 realizedYield,
        uint256 hedgerShare,
        uint256 userShare,
        uint256 treasuryShare
    );
    /// @notice Emitted when governance updates the annualized hedger funding rate.
    /// @param oldRateBps Previous funding rate (basis points)
    /// @param newRateBps New funding rate (basis points)
    event FundingRateUpdated(uint256 oldRateBps, uint256 newRateBps);

    /// @notice Emitted when the hedger yield recipient is updated by governance.
    /// @param oldRecipient Previous recipient address
    /// @param newRecipient New recipient address
    event HedgerYieldRecipientUpdated(address indexed oldRecipient, address indexed newRecipient);

    // HedgerSyncFailed event removed: dead — redeem hedger-sync is atomic
    // (failures revert rather than being swallowed), so it could never fire.

    event UsdcWithdrawnFromExternalVault(uint256 indexed vaultId, uint256 indexed usdcAmount, uint256 principalInVault);
    event HedgerRewardFeeSplitUpdated(uint256 previousSplit, uint256 newSplit);

    /// @notice Emitted when the oracle address is changed via updateOracle
    event OracleUpdated(address indexed oldOracle, address indexed newOracle);
    event ProtocolFeeRouted(string sourceType, uint256 totalFee, uint256 hedgerReserveShare, uint256 collectorShare);

    struct MintCommitPayload {
        address payer;
        address qeuroRecipient;
        uint256 usdcAmount;
        uint256 fee;
        uint256 netAmount;
        uint256 qeuroToMint;
        uint256 eurUsdPrice;
        bool isValidPrice;
        uint256 targetVaultId;
    }

    struct RedeemCommitPayload {
        address redeemer;
        uint256 qeuroAmount;
        uint256 usdcToReturn;
        uint256 netUsdcToReturn;
        uint256 fee;
        uint256 eurUsdPrice;
        bool isValidPrice;
        uint256 externalWithdrawalAmount;
    }

    // =============================================================================
    // MODIFIERS - Access control and security
    // =============================================================================

    /**
     * @notice Modifier to protect against flash loan attacks
     * @dev Uses the FlashLoanProtectionLibrary to check USDC balance consistency
     */
    modifier flashLoanProtection() {
        _flashLoanProtectionBefore();
        _;
        _flashLoanProtectionAfter();
    }

    modifier onlySelf() {
        _onlySelf();
        _;
    }

    /**
     * @notice Reverts unless caller is this contract.
     * @dev Internal guard used by `onlySelf` for explicit self-call commit functions.
     * @custom:security Prevents direct external invocation of commit-phase helpers.
     * @custom:validation Requires `msg.sender == address(this)`.
     * @custom:state-changes None.
     * @custom:events None.
     * @custom:errors Reverts with `NotAuthorized` when caller is not self.
     * @custom:reentrancy No external calls.
     * @custom:access Internal helper used by modifier.
     * @custom:oracle No oracle dependencies.
     */
    function _onlySelf() internal view {
        if (msg.sender != address(this)) revert CommonErrorLibrary.NotAuthorized();
    }

    function _flashLoanProtectionBefore() private {
        _flashLoanBalanceBefore = usdc.balanceOf(address(this));
    }

    function _flashLoanProtectionAfter() private view {
        uint256 balanceAfter = usdc.balanceOf(address(this));
        if (!FlashLoanProtectionLibrary.validateBalanceChange(_flashLoanBalanceBefore, balanceAfter, 0)) {
            revert HedgerPoolErrorLibrary.FlashLoanAttackDetected();
        }
    }

    // =============================================================================
    // INITIALIZER - Initial vault configuration
    // =============================================================================

    /**
     * @notice Constructor for QuantillonVault contract
     * @dev Disables initializers for security
     * @custom:security Disables initializers for security
     * @custom:validation No validation needed
     * @custom:state-changes Disables initializers
     * @custom:events No events emitted
     * @custom:errors No errors thrown
     * @custom:reentrancy No reentrancy protection needed
     * @custom:access No access restrictions
     * @custom:oracle No oracle dependencies
     */
    /// @custom:oz-upgrades-unsafe-allow constructor
    constructor() {
        _disableInitializers();
    }

    /**
     * @notice Initializes the vault with contracts and parameters
     * 
     * @param admin Address with administrator privileges
     * @param _qeuro Address of the QEURO token contract
     * @param _usdc Address of the USDC token contract
     * @param _oracle Address of the Oracle contract
     * @param _hedgerPool Address of the HedgerPool contract
     * @param _userPool Address of the UserPool contract
     * @param _timelock Address of the timelock contract
     * @param _feeCollector Address of the fee collector contract
     * 
     * @dev This function configures:
     *      1. Access roles
     *      2. References to external contracts
     *      3. Default protocol parameters
     *      4. Security (pause, reentrancy, upgrades)
     * @custom:security Validates input parameters and enforces security checks
     * @custom:validation Validates input parameters and business logic constraints
     * @custom:state-changes Initializes all contract state variables
     * @custom:events Emits relevant events for state changes
     * @custom:errors Throws custom errors for invalid conditions
     * @custom:reentrancy Not protected by a reentrancy guard
     * @custom:access Restricted to initializer modifier
     * @custom:oracle No oracle dependencies
     */
    function initialize(
        address admin,
        address _qeuro,
        address _usdc,
        address _oracle,
        address _hedgerPool,
        address _userPool,
        address _timelock,
        address _feeCollector
    ) public initializer {
        // Validation of critical parameters
        if (admin == address(0)) revert CommonErrorLibrary.ZeroAddress();
        if (_qeuro == address(0)) revert CommonErrorLibrary.InvalidToken();
        if (_usdc == address(0)) revert CommonErrorLibrary.InvalidToken();
        if (_oracle == address(0)) revert CommonErrorLibrary.InvalidOracle();
        // Note: HedgerPool and UserPool can be zero during initialization, but must be set before minting
        if (_timelock == address(0)) revert CommonErrorLibrary.ZeroAddress();
        if (_feeCollector == address(0)) revert CommonErrorLibrary.ZeroAddress();

        // Initialization of security modules
        __ReentrancyGuard_init();     // Reentrancy protection
        __AccessControl_init();        // Role system
        __Pausable_init();            // Pause mechanism
        __SecureUpgradeable_init(_timelock); // Secure upgrades

        // Configuration of access roles
        _grantRole(DEFAULT_ADMIN_ROLE, admin);
        _grantRole(GOVERNANCE_ROLE, admin);
        _grantRole(EMERGENCY_ROLE, admin);

        // Connections to external contracts
        qeuro = IQEUROToken(_qeuro);
        usdc = IERC20(_usdc);
        oracle = IOracle(_oracle);
        // HedgerPool and UserPool can be set later via update functions if addresses are zero
        if (_hedgerPool != address(0)) {
            hedgerPool = IHedgerPool(_hedgerPool);
        }
        if (_userPool != address(0)) {
            userPool = IUserPool(_userPool);
        }
        treasury = _timelock; // Set treasury to timelock
        feeCollector = _feeCollector; // Set fee collector

        // Default protocol parameters (fees start at 0, can be set via admin panel)
        mintFee = 0;
        redemptionFee = 0;
        hedgerRewardFeeSplit = 2e17; // 20%
        
        // Default collateralization parameters (in 18 decimals format for maximum precision)
        minCollateralizationRatioForMinting = MIN_COLLATERALIZATION_RATIO_FOR_MINTING;  // 105.000000% - minimum ratio for minting
        // Convert bps to protocol ratio format where 100% = 1e20.
        // 10100 bps => 10100 * 1e16 = 101000000000000000000 (101%)
        criticalCollateralizationRatio = CRITICAL_COLLATERALIZATION_RATIO_BPS * 1e16;
        
        // Initialize price tracking for flash loan protection
        lastValidEurUsdPrice = 0;       // Will be set on first price fetch
        lastPriceUpdateBlock = block.number;
    }


    // =============================================================================
    // CORE FUNCTIONS - Main mint/redeem functions
    // =============================================================================

    /**
     * @notice Mints QEURO tokens by swapping USDC
     * 
     * @param usdcAmount Amount of USDC to swap for QEURO
     * @param minQeuroOut Minimum amount of QEURO expected (slippage protection)
     * 
     * @dev Minting process:
     *      1. Fetch EUR/USD price from oracle
     *      2. Calculate amount of QEURO to mint
     *      3. Transfer USDC from user
     *      4. Update vault balances
     *      5. Mint QEURO to user
     * 
     * @dev Example: 1100 USDC → ~1000 QEURO (if EUR/USD = 1.10)
     *      Simple swap with protocol fee applied
     * @custom:security Validates input parameters and enforces security checks
     * @custom:validation Validates input parameters and business logic constraints
     * @custom:state-changes Updates contract state variables
     * @custom:events Emits relevant events for state changes
     * @custom:errors Throws custom errors for invalid conditions
     * @custom:reentrancy Protected by reentrancy guard
     * @custom:access No access restrictions
     * @custom:oracle Requires fresh oracle price data
     */
    // SECURITY: Protected by nonReentrant modifier; external calls to trusted Oracle contract
    function mintQEURO(
        uint256 usdcAmount,
        uint256 minQeuroOut
    ) external nonReentrant whenNotPaused flashLoanProtection {
        _mintQEUROFlow(msg.sender, msg.sender, usdcAmount, minQeuroOut, defaultStakingVaultId);
    }

    /**
     * @notice Mints QEURO and routes deployed USDC to a specific external vault id.
     * @dev Same mint flow as `mintQEURO`, but with explicit target vault routing.
     * @param usdcAmount Amount of USDC provided by caller (6 decimals).
     * @param minQeuroOut Minimum acceptable QEURO output (18 decimals).
     * @param vaultId Target staking vault id (0 disables auto-deploy routing).
     * @custom:security Protected by pause and reentrancy guards.
     * @custom:validation Reverts on invalid routing id, slippage, oracle, or collateral checks.
     * @custom:state-changes Updates mint accounting, fee routing, and optional external vault principal.
     * @custom:events Emits mint and vault deployment events in downstream flow.
     * @custom:errors Reverts on invalid inputs, oracle/CR checks, or integration failures.
     * @custom:reentrancy Guarded by `nonReentrant`.
     * @custom:access Public.
     * @custom:oracle Requires valid oracle reads in mint flow.
     */
    function mintQEUROToVault(
        uint256 usdcAmount,
        uint256 minQeuroOut,
        uint256 vaultId
    ) external nonReentrant whenNotPaused flashLoanProtection {
        _mintQEUROFlow(msg.sender, msg.sender, usdcAmount, minQeuroOut, vaultId);
    }

    /**
     * @notice Mints QEURO then stakes it into the stQEURO token for the selected vault id.
     * @dev Executes mint flow to this contract, stakes into `stQEUROTokenByVaultId[vaultId]`, then transfers stQEURO to caller.
     * @param usdcAmount Amount of USDC provided by caller (6 decimals).
     * @param minQeuroOut Minimum acceptable QEURO output from mint (18 decimals).
     * @param vaultId Target staking vault id used for routing and stQEURO token selection.
     * @param minStQEUROOut Minimum acceptable stQEURO output from staking.
     * @return qeuroMinted QEURO minted before staking.
     * @return stQEUROMinted stQEURO minted and sent to caller.
     * @custom:security Protected by pause and reentrancy guards.
     * @custom:validation Reverts on invalid vault id/token, slippage, and staking failures.
     * @custom:state-changes Updates mint accounting, optional external deployment, and stQEURO balances.
     * @custom:events Emits mint/deployment events and staking token events downstream.
     * @custom:errors Reverts on mint, routing, approval, staking, or transfer failures.
     * @custom:reentrancy Guarded by `nonReentrant`.
     * @custom:access Public.
     * @custom:oracle Requires valid oracle reads in mint flow.
     */
    function mintAndStakeQEURO(
        uint256 usdcAmount,
        uint256 minQeuroOut,
        uint256 vaultId,
        uint256 minStQEUROOut
    ) external nonReentrant whenNotPaused flashLoanProtection returns (uint256 qeuroMinted, uint256 stQEUROMinted) {
        qeuroMinted = _mintQEUROFlow(msg.sender, address(this), usdcAmount, minQeuroOut, vaultId);

        stQEUROMinted = SignedSettlementLibrary.stake(address(qeuro), stQEUROTokenByVaultId[vaultId], qeuroMinted, minStQEUROOut);
    }

    /**
     * @notice Shared mint pipeline used by mint entrypoints.
     * @dev Validates routing/oracle/collateral constraints, computes outputs, then dispatches commit phase.
     * @param payer Address funding the USDC transfer.
     * @param qeuroRecipient Address receiving minted QEURO.
     * @param usdcAmount Amount of USDC provided (6 decimals).
     * @param minQeuroOut Minimum acceptable QEURO output (18 decimals).
     * @param targetVaultId Vault id to auto-deploy net USDC principal into (0 disables routing).
     * @return qeuroToMint Final QEURO amount to mint.
     * @custom:security Enforces protocol collateralization, price deviation, and vault routing checks.
     * @custom:validation Reverts on invalid addresses/amounts, invalid routing, or failed risk checks.
     * @custom:state-changes Performs no direct writes until commit dispatch; writes occur in commit helper.
     * @custom:events Emits no events directly; commit helper emits mint/deployment events.
     * @custom:errors Reverts on any failed validation or risk check.
     * @custom:reentrancy Called from guarded external entrypoints.
     * @custom:access Internal helper.
     * @custom:oracle Uses live oracle reads for mint pricing and checks.
     */
    function _mintQEUROFlow(
        address payer,
        address qeuroRecipient,
        uint256 usdcAmount,
        uint256 minQeuroOut,
        uint256 targetVaultId
    ) internal returns (uint256 qeuroToMint) {
        if (signedExecutionEnabled) SignedExecutionPricing(address(executionPricing)).requireContext(msg.sender);
        CommonValidationLibrary.validatePositiveAmount(usdcAmount);
        if (payer == address(0) || qeuroRecipient == address(0)) revert CommonErrorLibrary.InvalidAddress();
        _validateMintRouting(targetVaultId);
        VaultYieldSettlementLibrary.Mint memory mint = VaultYieldSettlementLibrary.prepareMint(usdcAmount, minQeuroOut, lastValidEurUsdPrice, lastPriceUpdateBlock);
        qeuroToMint = mint.quantity;
        MintCommitPayload memory payload;
        payload.payer = payer;
        payload.qeuroRecipient = qeuroRecipient;
        payload.usdcAmount = usdcAmount;
        payload.fee = mint.fee;
        payload.netAmount = mint.backing;
        payload.qeuroToMint = mint.quantity;
        payload.eurUsdPrice = mint.price;
        payload.isValidPrice = true;
        payload.targetVaultId = targetVaultId;
        _dispatchMintCommit(payload);
    }

    /**
     * @notice Dispatches mint commit through explicit self-call.
     * @dev Preserves separation between validation/read phase and commit/interactions phase.
     * @param payload Packed mint commit payload.
     * @custom:security Uses `onlySelf`-guarded commit entrypoint.
     * @custom:validation Assumes payload was prepared by validated mint flow.
     * @custom:state-changes No direct state changes in dispatcher.
     * @custom:events No direct events in dispatcher.
     * @custom:errors Propagates commit-phase revert reasons.
     * @custom:reentrancy Called from guarded parent flow.
     * @custom:access Internal helper.
     * @custom:oracle No direct oracle reads.
     */
    function _dispatchMintCommit(MintCommitPayload memory payload) internal {
        this._mintQEUROCommit(
            payload.payer,
            payload.qeuroRecipient,
            payload.usdcAmount,
            payload.fee,
            payload.netAmount,
            payload.qeuroToMint,
            payload.eurUsdPrice,
            payload.isValidPrice,
            payload.targetVaultId
        );
    }

    /**
     * @notice Validates mint routing parameters for external vault deployment.
     * @dev `targetVaultId == 0` is allowed and means no auto-deploy.
     * @param targetVaultId Vault id requested for principal deployment.
     * @custom:security Ensures routing only targets active, configured adapters.
     * @custom:validation Reverts when non-zero vault id is inactive or adapter is unset.
     * @custom:state-changes No state changes.
     * @custom:events No events emitted.
     * @custom:errors Reverts with `InvalidVault` or `ZeroAddress` for invalid routing.
     * @custom:reentrancy Not applicable for view function.
     * @custom:access Internal helper.
     * @custom:oracle No oracle dependencies.
     */
    function _validateMintRouting(uint256 targetVaultId) internal view {
        VaultCollateralLibrary.validateRouting(stakingVaultAdapterById, stakingVaultActiveById, redemptionPriorityVaultIds, defaultStakingVaultId, targetVaultId);
    }

    /**
     * @notice Fetches and validates oracle prices required for minting.
     * @dev Reads EUR/USD and USDC/USD and verifies both are valid/non-zero.
     * @return eurUsdPrice Validated EUR/USD price.
     * @return isValid Validity flag returned by oracle for EUR/USD.
     * @custom:security Rejects invalid oracle outputs before mint accounting.
     * @custom:validation Reverts when oracle flags invalid or returns zero USDC/USD.
     * @custom:state-changes No state changes.
     * @custom:events No events emitted.
     * @custom:errors Reverts with `InvalidOraclePrice`.
     * @custom:reentrancy External oracle reads only.
     * @custom:access Internal helper.
     * @custom:oracle Requires live oracle reads.
     */
    function _getValidatedMintPrices() internal returns (uint256 eurUsdPrice, bool isValid) {
        (eurUsdPrice, isValid) = oracle.getEurUsdPrice();
        if (!isValid) revert CommonErrorLibrary.InvalidOraclePrice();
        // The USDC/USD price is not used (mint/redeem value USDC at $1),
        // so the previous fetch+validate only added a revert surface that could block
        // mint/redeem when the unused USDC feed went stale. Removed.
    }

    /**
     * @notice Enforces protocol-level mint eligibility constraints.
     * @dev Requires initialized price cache, active hedger liquidity, and collateralization allowance.
     *      The collateralization gate is evaluated against the supplied live `eurUsdPrice` (not the
     *      cached price) so the binding mint decision is consistent with the price used for the rest
     *      of the mint computation. The public `canMint()` view remains a cached-price advisory.
     * @param eurUsdPrice Live, validated EUR/USD price used to value QEURO debt for the CR gate (18 decimals).
     * @custom:security Prevents minting when safety prerequisites are unmet.
     * @custom:validation Reverts when cache is uninitialized, no hedger liquidity, or CR check fails.
     * @custom:state-changes No state changes.
     * @custom:events No events emitted.
     * @custom:errors Reverts with protocol-specific eligibility errors.
     * @custom:reentrancy Not applicable for view helper.
     * @custom:access Internal helper.
     * @custom:oracle Uses the supplied live EUR/USD price for the collateralization gate.
     */
    function _enforceMintEligibility(uint256 eurUsdPrice) internal view {
        ExecutionPricingLibrary.enforceMintEligibility(
            IERC20(address(qeuro)), hedgerPool, lastValidEurUsdPrice, eurUsdPrice, minCollateralizationRatioForMinting
        );
    }

    /**
     * @notice Enforces the EUR/USD deviation guard unless dev mode is enabled.
     * @dev Compares live price vs cached baseline and reverts when deviation exceeds the configured
     *      threshold. Shared by the mint and redeem flows so the guard exists once.
     * @param eurUsdPrice Current validated EUR/USD price.
     * @custom:security Blocks mint/redeem during abnormal price moves outside policy limits.
     * @custom:validation Reverts with `ExcessiveSlippage` when deviation rule is violated.
     * @custom:state-changes No state changes.
     * @custom:events Emits `PriceDeviationDetected` before reverting on violation.
     * @custom:errors Reverts with `ExcessiveSlippage`.
     * @custom:reentrancy No external calls besides pure library logic.
     * @custom:access Internal helper.
     * @custom:oracle Uses provided live oracle price and cached baseline.
     */
    function _enforcePriceDeviation(uint256 eurUsdPrice) internal {
        if (devModeEnabled) return;

        ExecutionPricingLibrary.enforceDeviation(eurUsdPrice, lastValidEurUsdPrice, lastPriceUpdateBlock);
    }

    /**
     * @notice Computes mint fee, net USDC, and QEURO output.
     * @dev Applies configured mint fee and slippage floor against `minQeuroOut`.
     * @param usdcAmount Gross USDC input (6 decimals).
     * @param eurUsdPrice Validated EUR/USD price.
     * @param minQeuroOut Minimum acceptable QEURO output.
     * @return fee Protocol fee deducted from `usdcAmount`.
     * @return netAmount Net USDC backing minted QEURO.
     * @return qeuroToMint QEURO output to mint.
     * @custom:security Enforces minimum-output slippage protection.
     * @custom:validation Reverts when computed output is below `minQeuroOut`.
     * @custom:state-changes No state changes.
     * @custom:events No events emitted.
     * @custom:errors Reverts with `ExcessiveSlippage`.
     * @custom:reentrancy Not applicable for pure arithmetic helper.
     * @custom:access Internal helper.
     * @custom:oracle Uses supplied validated oracle input.
     */
    function _computeMintAmounts(uint256 usdcAmount, uint256 eurUsdPrice, uint256 minQeuroOut)
        internal
        returns (uint256 fee, uint256 netAmount, uint256 qeuroToMint)
    {
        return ExecutionPricingLibrary.mint(executionPricing, usdcAmount, mintFee, eurUsdPrice, minQeuroOut);
    }

    /**
     * @notice Projected-CR guard against an arbitrary floor (18-dec ratio).
     * @dev The mint path uses the 105% minting floor, but the yield-credit path must
     *      NOT — crediting yield adds fully-backed collateral (1:1), so it can only pull
     *      CR toward 100% and can never make the protocol under-backed. Gating it on the
     *      mint floor would make yield undistributable whenever CR sits at the floor
     *      (the natural equilibrium), so yield crediting uses a 100% fully-backed floor.
     * @param netAmount Net USDC added by the operation (6 decimals)
     * @param qeuroToMint QEURO to be minted by the operation (18 decimals)
     * @param eurUsdPrice Live EUR/USD price used to value QEURO debt (18 decimals)
     * @param minRatio Minimum acceptable projected CR (18-dec ratio, e.g. 105e18)
     * @custom:security Reverts the caller if the projected CR would fall below minRatio
     * @custom:validation Reverts on zero projected backing requirement
     * @custom:state-changes None - view function
     * @custom:events None
     * @custom:errors InsufficientCollateralization / InvalidAmount
     * @custom:reentrancy Not applicable - view function
     * @custom:access Internal
     * @custom:oracle Consumes the supplied validated price; no direct oracle read
     */
    function _enforceProjectedCollateralizationFloor(
        uint256 netAmount,
        uint256 qeuroToMint,
        uint256 eurUsdPrice,
        uint256 minRatio
    ) internal view {
        ExecutionPricingLibrary.enforceCollateralization(
            _getTotalCollateralWithAccruedYield() + netAmount,
            qeuro.totalSupply() + qeuroToMint, eurUsdPrice, minRatio
        );
    }

    /**
     * @notice Commits mint flow effects/interactions after validation phase
     * @dev Called via explicit self-call from `mintQEURO` to separate validation and commit phases.
     * @param payer User receiving freshly minted QEURO
     * @param qeuroRecipient Address receiving minted QEURO output.
     * @param usdcAmount Gross USDC transferred in
     * @param fee Protocol fee portion from `usdcAmount`
     * @param netAmount Net USDC credited to collateral after fees
     * @param qeuroToMint QEURO amount to mint for `minter`
     * @param eurUsdPrice Validated EUR/USD price used for accounting cache
     * @param isValidPrice Whether oracle read used for cache timestamp was valid
     * @param targetVaultId Target vault id for optional auto-deployment (`0` disables deployment).
     * @custom:security Restricted by `onlySelf`; executed from `nonReentrant` parent flow
     * @custom:validation Assumes caller already validated collateralization and oracle constraints
     * @custom:state-changes Updates vault accounting, oracle cache timestamps, and optional Aave principal tracker
     * @custom:events Emits `QEUROminted` and potentially downstream fee/yield events
     * @custom:errors Token, hedger sync, fee routing, and Aave operations may revert
     * @custom:reentrancy Structured CEI commit path called from guarded parent
     * @custom:access External self-call entrypoint only
     * @custom:oracle Uses pre-validated oracle price input
     */
    function _mintQEUROCommit(
        address payer,
        address qeuroRecipient,
        uint256 usdcAmount,
        uint256 fee,
        uint256 netAmount,
        uint256 qeuroToMint,
        uint256 eurUsdPrice,
        bool isValidPrice,
        uint256 targetVaultId
    ) external onlySelf {
        uint256 autoDeployAmount = targetVaultId != 0 ? netAmount : 0;

        // EFFECTS
        _commitPriceCache(eurUsdPrice, isValidPrice);

        totalUsdcHeld += netAmount;
        totalMinted += qeuroToMint;

        if (autoDeployAmount > 0) {
            unchecked {
                totalUsdcHeld -= autoDeployAmount;
                principalUsdcByVaultId[targetVaultId] += autoDeployAmount;
                totalUsdcInExternalVaults += autoDeployAmount;
            }
        }

        _syncMintWithHedgersOrRevert(netAmount, eurUsdPrice, qeuroToMint);
        emit QEUROminted(payer, usdcAmount, qeuroToMint);

        VaultTransferLibrary.mint(payer, qeuroRecipient, usdcAmount, fee, netAmount, qeuroToMint, targetVaultId);
    }
    
    /**
     * @notice Internal function to auto-deploy USDC to Aave after minting
     * @dev Uses strict CEI ordering and lets failures revert to preserve accounting integrity
     * @param vaultId Target external vault id for deployment.
     * @param usdcAmount Amount of USDC to deploy (6 decimals)
     * @custom:security Updates accounting before external interaction to remove reentrancy windows
     * @custom:validation Validates MockAaveVault is set and amount > 0
     * @custom:state-changes Updates totalUsdcHeld and totalUsdcInAave before calling MockAaveVault
     * @custom:events Emits UsdcDeployedToAave on success
     * @custom:errors Reverts on failed deployment or invalid Aave return value
     * @custom:reentrancy Not protected - internal function only
     * @custom:access Internal function - no access restrictions
     * @custom:oracle No oracle dependencies
     */
    function _autoDeployToVault(uint256 vaultId, uint256 usdcAmount) internal {
        VaultTransferLibrary.deploy(vaultId, usdcAmount);
    }

    /**
     * @notice Redeems QEURO for USDC - automatically routes to normal or liquidation mode
     * 
     * @param qeuroAmount Amount of QEURO to swap for USDC
     * @param minUsdcOut Minimum amount of USDC expected
     * 
     * @dev Redeem process:
     *      1. Check if protocol is in liquidation mode (CR <= 101%)
     *      2. If liquidation mode: use pro-rata distribution based on actual USDC in vault
     *         - Payout = (qeuroAmount / totalSupply) * totalVaultUsdc
     *         - Hedger loses margin proportionally: (qeuroAmount / totalSupply) * hedgerMargin
     *         - Fees are always applied using `redemptionFee`
     *      3. If normal mode: use oracle price with standard fees
     *      4. Burn QEURO and transfer USDC
     * @custom:security Validates input parameters and enforces security checks
     * @custom:validation Validates input parameters and business logic constraints
     * @custom:state-changes Updates contract state variables
     * @custom:events Emits QEURORedeemed or LiquidationRedeemed based on mode
     * @custom:errors Throws custom errors for invalid conditions
     * @custom:reentrancy Protected by reentrancy guard
     * @custom:access No access restrictions
     * @custom:oracle Requires fresh oracle price data
     * @custom:security No flash loan protection needed - legitimate redemption operation
     */
    // SECURITY: Protected by nonReentrant modifier; external calls to trusted Oracle and MockAaveVault
    // slither-disable-next-line reentrancy-benign
    function redeemQEURO(
        uint256 qeuroAmount,
        uint256 minUsdcOut
    ) external nonReentrant whenNotPaused {
        if (signedExecutionEnabled) SignedExecutionPricing(address(executionPricing)).requireContext(msg.sender);
        // CHECKS
        CommonValidationLibrary.validatePositiveAmount(qeuroAmount);

        // Cache oracle price at start to use one validated price for routing and payout.
        (uint256 eurUsdPrice, bool isValid) = oracle.getEurUsdPrice();
        if (!isValid) revert CommonErrorLibrary.InvalidOraclePrice();

        // Price deviation check using cached price (skip if dev mode is enabled)
        _enforcePriceDeviation(eurUsdPrice);

        // Check if protocol is in liquidation mode using the same live price used for payout.
        // Route on the raw 18-decimal ratio (no bps flooring) so near-threshold routing is exact;
        // the bps value is derived only for event reporting in liquidation mode.
        uint256 currentRatio18Dec = _getProtocolCollateralizationRatioAtPrice(eurUsdPrice);
        uint256 collateralizationRatioBps = currentRatio18Dec / 1e16;

        // Route to liquidation mode if current CR is at/below configured critical threshold
        if (currentRatio18Dec > 0 && currentRatio18Dec <= criticalCollateralizationRatio) {
            if (signedExecutionEnabled) SignedExecutionPricing(address(executionPricing)).consumeLiquidation(qeuroAmount);
            _redeemLiquidationMode(qeuroAmount, minUsdcOut, collateralizationRatioBps, eurUsdPrice, isValid);
            return;
        }

        // Normal mode redemption
        // Calculate USDC to return using validated oracle price
        (uint256 usdcToReturn, uint256 netUsdcToReturn, uint256 fee) =
            ExecutionPricingLibrary.redeem(executionPricing, qeuroAmount, redemptionFee, eurUsdPrice, minUsdcOut);

        // Check if total available USDC (vault + Aave principal + accrued Aave yield) is sufficient.
        uint256 totalAvailable = _getTotalCollateralWithAccruedYield();
        if (totalAvailable < usdcToReturn) revert CommonErrorLibrary.InsufficientBalance();

        if (address(hedgerPool) == address(0)) revert CommonErrorLibrary.InvalidVault();

        uint256 externalWithdrawalAmount = _planExternalVaultWithdrawal(usdcToReturn);
        RedeemCommitPayload memory payload;
        payload.redeemer = msg.sender;
        payload.qeuroAmount = qeuroAmount;
        payload.usdcToReturn = usdcToReturn;
        payload.netUsdcToReturn = netUsdcToReturn;
        payload.fee = fee;
        payload.eurUsdPrice = eurUsdPrice;
        payload.isValidPrice = isValid;
        payload.externalWithdrawalAmount = externalWithdrawalAmount;
        _dispatchRedeemCommit(payload);
    }

    /**
     * @notice Dispatches redeem commit through explicit self-call.
     * @dev Preserves separation between validation/read phase and commit/interactions phase.
     * @param payload Packed redeem commit payload.
     * @custom:security Uses `onlySelf`-guarded commit entrypoint.
     * @custom:validation Assumes payload was prepared by validated redeem flow.
     * @custom:state-changes No direct state changes in dispatcher.
     * @custom:events No direct events in dispatcher.
     * @custom:errors Propagates commit-phase revert reasons.
     * @custom:reentrancy Called from guarded parent flow.
     * @custom:access Internal helper.
     * @custom:oracle No direct oracle reads.
     */
    function _dispatchRedeemCommit(RedeemCommitPayload memory payload) internal {
        this._redeemQEUROCommit(
            payload.redeemer,
            payload.qeuroAmount,
            payload.usdcToReturn,
            payload.netUsdcToReturn,
            payload.fee,
            payload.eurUsdPrice,
            payload.isValidPrice,
            payload.externalWithdrawalAmount
        );
    }

    /**
     * @notice Commits normal-mode redemption effects/interactions after validation
     * @dev Called via explicit self-call from `redeemQEURO`.
     * @param redeemer User redeeming QEURO
     * @param qeuroAmount QEURO amount burned from `redeemer`
     * @param usdcToReturn Gross USDC redemption amount before fee transfer split
     * @param netUsdcToReturn Net USDC transferred to the redeemer
     * @param fee Protocol fee amount from redemption
     * @param eurUsdPrice Validated EUR/USD price used for cache update
     * @param isValidPrice Whether oracle read used for cache timestamp was valid
     * @param externalWithdrawalAmount Planned USDC amount to source from Aave (if needed)
     * @custom:security Restricted by `onlySelf`; called from `nonReentrant` parent flow
     * @custom:validation Reverts if held liquidity is insufficient or mint tracker underflows
     * @custom:state-changes Updates collateral/mint trackers and price cache
     * @custom:events Emits `QEURORedeemed` and downstream fee routing events
     * @custom:errors Reverts on insufficient balances, token failures, or downstream integration failures
     * @custom:reentrancy CEI commit path invoked from guarded parent
     * @custom:access External self-call entrypoint only
     * @custom:oracle Uses pre-validated oracle price input
     */
    function _redeemQEUROCommit(
        address redeemer,
        uint256 qeuroAmount,
        uint256 usdcToReturn,
        uint256 netUsdcToReturn,
        uint256 fee,
        uint256 eurUsdPrice,
        bool isValidPrice,
        uint256 externalWithdrawalAmount
    ) external onlySelf {
        uint256 externalWithdrawn;
        if (externalWithdrawalAmount > 0) {
            externalWithdrawn = _withdrawUsdcFromExternalVaults(externalWithdrawalAmount);
        }
        uint256 projectedHeld = totalUsdcHeld + externalWithdrawn;
        if (projectedHeld < usdcToReturn) revert CommonErrorLibrary.InsufficientBalance();

        // EFFECTS
        _commitPriceCache(eurUsdPrice, isValidPrice);

        totalUsdcHeld = projectedHeld - usdcToReturn;
        if (totalMinted < qeuroAmount) revert CommonErrorLibrary.InvalidAmount();
        totalMinted -= qeuroAmount;

        _syncRedeemWithHedgers(usdcToReturn, eurUsdPrice, qeuroAmount);
        emit QEURORedeemed(redeemer, qeuroAmount, netUsdcToReturn);

        VaultTransferLibrary.redeem(redeemer, qeuroAmount, usdcToReturn, netUsdcToReturn, fee);
    }

    /**
     * @notice Internal function for liquidation mode redemption (pro-rata based on actual USDC)
     * @dev Called by redeemQEURO when protocol is in liquidation mode (CR <= 101%)
     * @dev Key formulas:
     *      - Payout = (qeuroAmount / totalSupply) * totalVaultUsdc (actual USDC, not market value)
     *      - Hedger loss = (qeuroAmount / totalSupply) * hedgerMargin (proportional margin reduction)
     *      - Fees applied using `redemptionFee`
     * @param qeuroAmount Amount of QEURO to redeem (18 decimals)
     * @param minUsdcOut Minimum USDC expected (slippage protection)
     * @param collateralizationRatioBps Current CR in basis points (for event emission)
     */
    /**
     * @notice Internal function to handle QEURO redemption in liquidation mode (CR ≤ 101%)
     * @dev Called by redeemQEURO when protocol enters liquidation mode
     * 
     * Liquidation Mode Formulas:
     * 1. userPayout = (qeuroAmount / totalQEUROSupply) × totalVaultUSDC
     *    - Pro-rata distribution based on actual USDC, NOT fair value
     *    - If CR < 100%, users take a haircut
     *    - If CR > 100%, users receive a small premium
     * 
     * 2. hedgerLoss = (qeuroAmount / totalQEUROSupply) × hedgerMargin
     *    - Hedger absorbs proportional margin loss
     *    - Recorded via hedgerPool.recordLiquidationRedeem()
     * 
     * In liquidation mode, hedger's unrealizedPnL = -margin (all margin at risk).
     * 
     * @param qeuroAmount Amount of QEURO to redeem (18 decimals)
     * @param minUsdcOut Minimum USDC expected (slippage protection, 6 decimals)
     * @param collateralizationRatioBps Current protocol CR in basis points (10000 = 100%)
     * @param eurUsdPrice Live, validated EUR/USD price routed in from `redeemQEURO` (18 decimals)
     * @param isValidPrice Validity flag for the routed oracle price, used for cache timestamping
     * @custom:security Internal function - handles liquidation redemptions with pro-rata distribution
     * @custom:validation Validates totalSupply > 0, oracle price valid, usdcPayout >= minUsdcOut, sufficient balance
     * @custom:state-changes Reduces totalUsdcHeld, totalMinted, calls hedgerPool.recordLiquidationRedeem
     * @custom:events Emits LiquidationRedeemed
     * @custom:errors Reverts with InvalidAmount, InvalidOraclePrice, ExcessiveSlippage, InsufficientBalance
     * @custom:reentrancy Protected by CEI pattern - state changes before external calls
     * @custom:access Internal function - called by redeemQEURO
     * @custom:oracle Requires valid EUR/USD price from oracle
     */
    // SECURITY: Internal function called from nonReentrant redeemQEURO; trusted Oracle and MockAaveVault
    function _redeemLiquidationMode(
        uint256 qeuroAmount,
        uint256 minUsdcOut,
        uint256 collateralizationRatioBps,
        uint256 eurUsdPrice,
        bool isValidPrice
    ) internal {
        // Get total QEURO supply for pro-rata calculation
        uint256 totalSupply = qeuro.totalSupply();
        if (totalSupply == 0) revert CommonErrorLibrary.InvalidAmount();

        // Calculate pro-rata payout based on actual USDC available.
        uint256 totalCollateralUsdc = _getTotalCollateralWithAccruedYield();
        uint256 usdcPayout = qeuroAmount.mulDiv(totalCollateralUsdc, totalSupply);

        // Calculate fees and net payout
        (uint256 fee, uint256 netUsdcPayout) = _calculateLiquidationFees(usdcPayout);

        // Validate slippage against net (post-fee) amount so minUsdcOut applies to what user actually receives
        if (netUsdcPayout < minUsdcOut) revert CommonErrorLibrary.ExcessiveSlippage();

        // Determine if premium or haircut
        uint256 fairValueUsdc = qeuroAmount.mulDiv(eurUsdPrice, 1e18) / 1e12;
        bool isPremium = usdcPayout >= fairValueUsdc;

        uint256 externalWithdrawalAmount = _planExternalVaultWithdrawal(usdcPayout);
        LiquidationCommitParams memory params = LiquidationCommitParams({
            redeemer: msg.sender,
            qeuroAmount: qeuroAmount,
            totalSupply: totalSupply,
            usdcPayout: usdcPayout,
            netUsdcPayout: netUsdcPayout,
            fee: fee,
            collateralizationRatioBps: collateralizationRatioBps,
            eurUsdPrice: eurUsdPrice,
            isValidPrice: isValidPrice,
            isPremium: isPremium,
            externalWithdrawalAmount: externalWithdrawalAmount
        });
        _redeemLiquidationCommit(params);
    }

    /**
     * @notice Commits liquidation-mode redemption effects/interactions
     * @dev Called from `_redeemLiquidationMode`.
     * @param params Packed liquidation commit values
     * @custom:security Called from guarded liquidation flow
     * @custom:validation Reverts on insufficient balances or mint tracker underflow
     * @custom:state-changes Updates collateral/mint trackers and notifies hedger pool liquidation accounting
     * @custom:events Emits `LiquidationRedeemed` and downstream fee routing events
     * @custom:errors Reverts on balance/transfer/integration failures
     * @custom:reentrancy CEI commit path invoked from `nonReentrant` parent
     * @custom:access Internal helper
     * @custom:oracle No direct oracle reads (uses precomputed inputs)
     */
    function _redeemLiquidationCommit(LiquidationCommitParams memory params) internal {
        uint256 externalWithdrawn;
        if (params.externalWithdrawalAmount > 0) {
            externalWithdrawn = _withdrawUsdcFromExternalVaults(params.externalWithdrawalAmount);
        }
        uint256 projectedHeld = totalUsdcHeld + externalWithdrawn;
        if (projectedHeld < params.usdcPayout) revert CommonErrorLibrary.InsufficientBalance();

        _commitPriceCache(params.eurUsdPrice, params.isValidPrice);

        totalUsdcHeld = projectedHeld - params.usdcPayout;
        if (totalMinted < params.qeuroAmount) revert CommonErrorLibrary.InvalidAmount();
        totalMinted -= params.qeuroAmount;

        _notifyHedgerPoolLiquidation(params.qeuroAmount, params.totalSupply);
        emit LiquidationRedeemed(
            params.redeemer,
            params.qeuroAmount,
            params.netUsdcPayout,
            params.collateralizationRatioBps,
            params.isPremium
        );

        qeuro.burn(params.redeemer, params.qeuroAmount);
        usdc.safeTransfer(params.redeemer, params.netUsdcPayout);
        _transferLiquidationFees(params.fee);
    }

    /**
     * @notice Calculates required Aave withdrawal to satisfy a USDC payout
     * @dev Returns zero when vault-held USDC already covers `requiredUsdc`.
     * @param requiredUsdc Target USDC amount that must be available in vault balance
     * @return vaultWithdrawalAmount Additional USDC that should be sourced from Aave
     * @custom:security Enforces that Aave vault is configured before planning an Aave-backed withdrawal
     * @custom:validation Reverts with `InsufficientBalance` when deficit exists and Aave is not configured
     * @custom:state-changes None
     * @custom:events None
     * @custom:errors Reverts with `InsufficientBalance` when no Aave source exists for deficit
     * @custom:reentrancy No external calls
     * @custom:access Internal helper
     * @custom:oracle No oracle dependencies
     */
    function _planExternalVaultWithdrawal(uint256 requiredUsdc) internal view returns (uint256 vaultWithdrawalAmount) {
        if (requiredUsdc == 0 || totalUsdcHeld >= requiredUsdc) {
            return 0;
        }
        if (totalUsdcInExternalVaults == 0) revert CommonErrorLibrary.InsufficientBalance();
        vaultWithdrawalAmount = requiredUsdc - totalUsdcHeld;
        if (vaultWithdrawalAmount > totalUsdcInExternalVaults) revert CommonErrorLibrary.InsufficientBalance();
    }

    /**
     * @notice Calculates liquidation fees from gross liquidation payout.
     * @dev Fees are always applied in liquidation mode: `fee = usdcPayout * redemptionFee / 1e18`.
     * @param usdcPayout Gross payout amount
     * @return fee Fee amount
     * @return netPayout Net payout after fees
     * @custom:security View only
     * @custom:validation Uses current `redemptionFee` in 1e18 precision
     * @custom:state-changes None
     * @custom:events None
     * @custom:errors None
     * @custom:reentrancy None
     * @custom:access Internal
     * @custom:oracle None
     */
    function _calculateLiquidationFees(uint256 usdcPayout) internal view returns (uint256 fee, uint256 netPayout) {
        // Fees are always taken during liquidation (TAKES_FEES_DURING_LIQUIDATION was always true)
        fee = usdcPayout.mulDiv(redemptionFee, 1e18);
        netPayout = usdcPayout - fee;
    }

    /**
     * @notice Notifies hedger pool of liquidation redemption for margin adjustment.
     * @dev When hedger collateral exists, this call is atomic and must succeed.
     *      It is skipped only when HedgerPool is unset or has zero collateral.
     * @param qeuroAmount Amount of QEURO being redeemed
     * @param totalSupply Total QEURO supply for pro-rata calculation
     * @custom:security Reverts liquidation flow if HedgerPool call fails while collateral exists
     * @custom:validation Skips only when HedgerPool is zero or totalMargin is 0
     * @custom:state-changes HedgerPool state via recordLiquidationRedeem
     * @custom:events Via HedgerPool
     * @custom:errors Bubbles HedgerPool errors in atomic path
     * @custom:reentrancy External call to HedgerPool
     * @custom:access Internal
     * @custom:oracle None
     */
    function _notifyHedgerPoolLiquidation(uint256 qeuroAmount, uint256 totalSupply) internal {
        if (address(hedgerPool) == address(0)) return;
        uint256 hedgerCollateral = hedgerPool.totalMargin();
        if (hedgerCollateral == 0) return;
        // Liquidation accounting must be atomic when hedger collateral exists.
        hedgerPool.recordLiquidationRedeem(qeuroAmount, totalSupply);
    }

    /**
     * @notice Transfers liquidation fees to fee collector if applicable
     * @dev Approves USDC to FeeCollector and calls collectFees; no-op if fees disabled or fee is 0
     * @param fee Fee amount to transfer
     * @custom:security Requires approve and collectFees to succeed
     * @custom:validation `fee > 0`
     * @custom:state-changes USDC balance of feeCollector
     * @custom:events Via FeeCollector
     * @custom:errors TokenTransferFailed if approve fails
     * @custom:reentrancy External call to FeeCollector
     * @custom:access Internal
     * @custom:oracle None
     */
    function _transferLiquidationFees(uint256 fee) internal {
        _routeProtocolFees(fee, "liquidation");
    }

    // =============================================================================
    // VIEW FUNCTIONS - Read functions for monitoring
    // =============================================================================

    /**
     * @notice Retrieves the vault's global metrics
     * @dev Returns comprehensive vault metrics for monitoring and analytics
     * @return totalUsdcHeld_ Total USDC held directly in the vault
     * @return totalMinted_ Total QEURO minted
     * @return totalDebtValue Total debt value in USD
     * @return totalUsdcInExternalVaults_ Total USDC deployed to Aave for yield
     * @return totalUsdcAvailable_ Total USDC available (vault + Aave)
     * @custom:security Validates input parameters and enforces security checks
     * @custom:validation Validates input parameters and business logic constraints
     * @custom:state-changes No state changes
     * @custom:events No events emitted
     * @custom:errors No errors thrown
     * @custom:reentrancy No reentrancy protection needed
     * @custom:access No access restrictions
     * @custom:oracle No oracle dependencies
     */
    /**
     * @notice Checks if the protocol is properly collateralized by hedgers
     * @dev Public view function to check collateralization status
     * @return isCollateralized True if protocol has active hedging positions
     * @return totalMargin Total margin in HedgerPool (0 if not set)
     * @custom:security No security validations required - view function
     * @custom:validation No input validation required - view function
     * @custom:state-changes No state changes - view function only
     * @custom:events No events emitted
     * @custom:errors No errors thrown - safe view function
     * @custom:reentrancy Not applicable - view function
     * @custom:access Public - anyone can check collateralization status
     * @custom:oracle No oracle dependencies
     */
    function isProtocolCollateralized() external view returns (bool isCollateralized, uint256 totalMargin) {
        if (address(hedgerPool) == address(0)) {
            return (false, 0);
        }
        
        totalMargin = hedgerPool.totalMargin();
        isCollateralized = totalMargin > 0;
    }


    // =============================================================================
    // GOVERNANCE FUNCTIONS - Governance functions
    // =============================================================================

    /**
     * @notice Updates the vault parameters (governance only)
     * 
     * @param _mintFee New minting fee (1e18 precision, 1e18 = 100%)
     * @param _redemptionFee New redemption fee (1e18 precision, 1e18 = 100%)
     * 
     * @dev Safety constraints:
     *      - Fees <= 5% (user protection)
     * @custom:security Validates input parameters and enforces security checks
     * @custom:validation Validates input parameters and business logic constraints
     * @custom:state-changes Updates contract state variables
     * @custom:events Emits relevant events for state changes
     * @custom:errors Throws custom errors for invalid conditions
     * @custom:reentrancy Not protected by a reentrancy guard
     * @custom:access Restricted to GOVERNANCE_ROLE
     * @custom:oracle No oracle dependencies
     */
    function updateParameters(
        uint256 _mintFee,
        uint256 _redemptionFee
    ) external onlyRole(GOVERNANCE_ROLE) {
        if (_mintFee > 5e16) revert VaultErrorLibrary.FeeTooHigh();
        if (_redemptionFee > 5e16) revert VaultErrorLibrary.FeeTooHigh();

        mintFee = _mintFee;
        redemptionFee = _redemptionFee;

        emit ParametersUpdated("fees", _mintFee, _redemptionFee);
    }

    /**
     * @notice Updates the fee share routed to HedgerPool reward reserve.
     * @dev Governance-controlled split applied in `_routeProtocolFees`.
     * @param newSplit Share in 1e18 precision (1e18 = 100%).
     * @custom:security Restricted to governance and bounded by max split constant.
     * @custom:validation Reverts when `newSplit` exceeds `MAX_HEDGER_REWARD_FEE_SPLIT`.
     * @custom:state-changes Updates `hedgerRewardFeeSplit`.
     * @custom:events Emits `HedgerRewardFeeSplitUpdated`.
     * @custom:errors Reverts with `ConfigValueTooHigh` on invalid split.
     * @custom:reentrancy Not applicable - simple state update.
     * @custom:access Restricted to `GOVERNANCE_ROLE`.
     * @custom:oracle No oracle interaction.
     */
    function updateHedgerRewardFeeSplit(uint256 newSplit) external onlyRole(GOVERNANCE_ROLE) {
        if (newSplit > MAX_HEDGER_REWARD_FEE_SPLIT) revert CommonErrorLibrary.ConfigValueTooHigh();
        uint256 oldSplit = hedgerRewardFeeSplit;
        hedgerRewardFeeSplit = newSplit;
        emit HedgerRewardFeeSplitUpdated(oldSplit, newSplit);
    }

    /**
     * @notice Updates the collateralization thresholds (governance only)
     * 
     * @param _minCollateralizationRatioForMinting New minimum collateralization ratio for minting (in 18 decimals)
     * @param _criticalCollateralizationRatio New critical collateralization ratio for liquidation (in 18 decimals)
     * 
     * @dev Safety constraints:
     *      - minCollateralizationRatioForMinting >= 101000000000000000000 (101.000000% minimum = 101 * 1e18)
     *      - criticalCollateralizationRatio <= minCollateralizationRatioForMinting
     *      - criticalCollateralizationRatio >= 100000000000000000000 (100.000000% minimum = 100 * 1e18)
     * @custom:security Validates input parameters and enforces security checks
     * @custom:validation Validates input parameters and business logic constraints
     * @custom:state-changes Updates contract state variables
     * @custom:events Emits relevant events for state changes
     * @custom:errors Throws custom errors for invalid conditions
     * @custom:reentrancy Not protected by a reentrancy guard
     * @custom:access Restricted to GOVERNANCE_ROLE
     * @custom:oracle No oracle dependencies
     */
    function updateCollateralizationThresholds(
        uint256 _minCollateralizationRatioForMinting,
        uint256 _criticalCollateralizationRatio
    ) external onlyRole(GOVERNANCE_ROLE) {
        if (_minCollateralizationRatioForMinting < MIN_ALLOWED_COLLATERALIZATION_RATIO) revert CommonErrorLibrary.InvalidThreshold();
        if (_criticalCollateralizationRatio < MIN_ALLOWED_CRITICAL_RATIO) revert CommonErrorLibrary.InvalidThreshold();
        if (_criticalCollateralizationRatio > _minCollateralizationRatioForMinting) revert CommonErrorLibrary.InvalidThreshold();

        minCollateralizationRatioForMinting = _minCollateralizationRatioForMinting;
        criticalCollateralizationRatio = _criticalCollateralizationRatio;

        emit CollateralizationThresholdsUpdated(
            _minCollateralizationRatioForMinting,
            _criticalCollateralizationRatio,
            msg.sender
        );
    }

    /**
     * @notice Updates the oracle address
     * @dev Updates the oracle contract address for price feeds
     * @param _oracle New oracle address
      * @custom:security Validates input parameters and enforces security checks
      * @custom:validation Reverts if the new oracle is the zero address
      * @custom:state-changes Updates the oracle address
      * @custom:events Emits OracleUpdated(oldOracle, newOracle)
      * @custom:errors Throws InvalidOracle if the new oracle is the zero address
      * @custom:reentrancy Not protected - single state write, no external calls
      * @custom:access Restricted to GOVERNANCE_ROLE
      * @custom:oracle Sets the oracle address; does not read price data
     */
    function updateOracle(address _oracle) external onlyRole(GOVERNANCE_ROLE) {
        if (_oracle == address(0)) revert CommonErrorLibrary.InvalidOracle();
        emit OracleUpdated(address(oracle), _oracle);
        oracle = IOracle(_oracle);
    }

    /**
     * @notice Updates the HedgerPool address
     * @dev Updates the HedgerPool contract address for collateralization checks
     * @param _hedgerPool New HedgerPool address
     * @custom:security Validates input parameters and enforces security checks
     * @custom:validation Validates input parameters and business logic constraints
     * @custom:state-changes Updates contract state variables
     * @custom:events No events emitted
     * @custom:errors Throws custom errors for invalid conditions
     * @custom:reentrancy Not protected by a reentrancy guard
     * @custom:access Restricted to GOVERNANCE_ROLE
     * @custom:oracle No oracle dependencies
     */
    function updateHedgerPool(address _hedgerPool) external onlyRole(GOVERNANCE_ROLE) {
        if (_hedgerPool == address(0)) revert CommonErrorLibrary.InvalidVault();
        hedgerPool = IHedgerPool(_hedgerPool);
    }
    
    /**
     * @notice Updates the UserPool address
     * @dev Updates the UserPool contract address for user deposit tracking
     * @param _userPool New UserPool address
     * @custom:security Validates input parameters and enforces security checks
     * @custom:validation Validates input parameters and business logic constraints
     * @custom:state-changes Updates contract state variables
     * @custom:events No events emitted
     * @custom:errors Throws custom errors for invalid conditions
     * @custom:reentrancy Not protected by a reentrancy guard
     * @custom:access Restricted to GOVERNANCE_ROLE
     * @custom:oracle No oracle dependencies
     */
    function updateUserPool(address _userPool) external onlyRole(GOVERNANCE_ROLE) {
        if (_userPool == address(0)) revert CommonErrorLibrary.InvalidVault();
        userPool = IUserPool(_userPool);
    }
    
    /**
     * @notice Updates the fee collector address
     * @dev Only governance role can update the fee collector address
     * @param _feeCollector New fee collector address
     * @custom:security Validates address is not zero before updating
     * @custom:validation Ensures _feeCollector is not address(0)
     * @custom:state-changes Updates feeCollector state variable
     * @custom:events No events emitted
     * @custom:errors Reverts if _feeCollector is address(0)
     * @custom:reentrancy No reentrancy risk, simple state update
     * @custom:access Restricted to GOVERNANCE_ROLE
     * @custom:oracle No oracle dependencies
     */
    function updateFeeCollector(address _feeCollector) external onlyRole(GOVERNANCE_ROLE) {
        if (_feeCollector == address(0)) revert CommonErrorLibrary.ZeroAddress();
        feeCollector = _feeCollector;
    }

    /**
     * @notice Configures adapter and activation status for a vault id.
     * @dev Governance management entrypoint for external staking vault routing.
     * @param vaultId Vault id to configure.
     * @param adapter Adapter contract implementing `IExternalStakingVault`.
     * @param active Activation flag controlling whether vault id is eligible for routing.
     * @custom:security Restricted to `GOVERNANCE_ROLE`.
     * @custom:validation Reverts on zero vault id or zero adapter address.
     * @custom:state-changes Updates adapter mapping and active-status mapping for `vaultId`.
     * @custom:events Emits `StakingVaultConfigured`.
     * @custom:errors Reverts with `InvalidVault` or `ZeroAddress`.
     * @custom:reentrancy No reentrancy-sensitive external calls.
     * @custom:access Governance-only.
     * @custom:oracle No oracle dependencies.
     */
    function setStakingVault(uint256 vaultId, address adapter, bool active) external onlyRole(GOVERNANCE_ROLE) {
        StakingYieldLibrary.configureAdapter(
            stakingVaultAdapterById, stakingVaultActiveById, principalUsdcByVaultId,
            vaultId, adapter, active, paused()
        );
    }

    /**
     * @notice Records a loss of externally deployed principal.
     * @dev The loss is socialised through the vault collateral account; hedger margin is
     *      untouched and the existing collateralization/liquidation rules apply.
     * @param vaultId External vault identifier.
     * @custom:security Governance-only accounting correction.
     * @custom:validation Requires a configured adapter and a lower reported underlying value.
     * @custom:state-changes Reduces tracked external principal and aggregate external collateral.
     * @custom:events Emits `ExternalVaultLossRealized`.
     * @custom:errors InvalidVault, ZeroAddress, or InvalidCondition.
     * @custom:reentrancy Adapter read is view-only.
     * @custom:access Governance role.
     * @custom:oracle No oracle dependency.
     */
    function realizeExternalLoss(uint256 vaultId) external onlyRole(GOVERNANCE_ROLE) {
        totalUsdcInExternalVaults -= StakingYieldLibrary.realizeLoss(
            stakingVaultAdapterById, principalUsdcByVaultId, vaultId
        );
    }

    /**
     * @notice Sets default vault id used for mint routing and fallback redemption priority.
     * @dev `vaultId == 0` clears default routing.
     * @param vaultId New default vault id (or 0 to clear).
     * @custom:security Restricted to `GOVERNANCE_ROLE`.
     * @custom:validation Non-zero ids must be active and have a configured adapter.
     * @custom:state-changes Updates `defaultStakingVaultId`.
     * @custom:events Emits `DefaultStakingVaultUpdated`.
     * @custom:errors Reverts with `InvalidVault`/`ZeroAddress` for invalid non-zero ids.
     * @custom:reentrancy No reentrancy-sensitive external calls.
     * @custom:access Governance-only.
     * @custom:oracle No oracle dependencies.
     */
    function setDefaultStakingVaultId(uint256 vaultId) external onlyRole(GOVERNANCE_ROLE) {
        if (vaultId != 0) {
            if (!stakingVaultActiveById[vaultId]) revert CommonErrorLibrary.InvalidVault();
            if (address(stakingVaultAdapterById[vaultId]) == address(0)) revert CommonErrorLibrary.ZeroAddress();
        }
        uint256 previous = defaultStakingVaultId;
        StakingYieldLibrary.validateRedemptionCoverage(
            principalUsdcByVaultId, redemptionPriorityVaultIds, vaultId, totalUsdcInExternalVaults
        );
        defaultStakingVaultId = vaultId;
        emit DefaultStakingVaultUpdated(previous, vaultId);
    }

    /**
     * @notice Sets ordered vault ids used when sourcing redemption liquidity from external vaults.
     * @dev Replaces the full priority array with provided values.
     * @param vaultIds Ordered vault ids to use for redemption withdrawals.
     * @custom:security Restricted to `GOVERNANCE_ROLE`.
     * @custom:validation Each id must be non-zero, active, and mapped to a configured adapter.
     * @custom:state-changes Replaces `redemptionPriorityVaultIds`.
     * @custom:events Emits `RedemptionPriorityUpdated`.
     * @custom:errors Reverts with `InvalidVault`/`ZeroAddress` on invalid entries.
     * @custom:reentrancy No reentrancy-sensitive external calls.
     * @custom:access Governance-only.
     * @custom:oracle No oracle dependencies.
     */
    function setRedemptionPriority(uint256[] calldata vaultIds) external onlyRole(GOVERNANCE_ROLE) {
        StakingYieldLibrary.setPriority(
            stakingVaultAdapterById, stakingVaultActiveById, redemptionPriorityVaultIds, vaultIds
        );
        StakingYieldLibrary.validateRedemptionCoverage(
            principalUsdcByVaultId, redemptionPriorityVaultIds, defaultStakingVaultId, totalUsdcInExternalVaults
        );
    }

    /**
     * @notice Registers this vault in stQEUROFactory using strict self-call semantics.
     * @dev Previews deterministic token address, binds local state, then executes factory registration and verifies match.
     * @param factory Address of stQEUROFactory.
     * @param vaultId Desired vault id in the factory registry.
     * @param vaultName Uppercase alphanumeric vault name.
     * @return token Newly deployed stQEURO token address.
     * @custom:security Restricted to governance and protected by `nonReentrant`.
     * @custom:validation Requires non-zero factory address, non-zero vault id, and uninitialized local stQEURO state.
     * @custom:state-changes Sets `stQEUROFactory`, `stQEUROToken`, and `stQEUROVaultId` for this vault.
     * @custom:events Emits `StQEURORegistered` after successful factory registration.
     * @custom:errors Reverts on invalid inputs, duplicate initialization, or mismatched preview/registered token address.
     * @custom:reentrancy Guarded by `nonReentrant`; state binding follows CEI before external registration call.
     * @custom:access Restricted to `GOVERNANCE_ROLE`.
     * @custom:oracle No oracle dependencies.
     */
    // nonReentrant covers factory registration and the subsequent factory-binding commit.
    // slither-disable-next-line reentrancy-benign
    function selfRegisterStQEURO(address factory, uint256 vaultId, string calldata vaultName)
        external
        onlyRole(GOVERNANCE_ROLE)
        nonReentrant
        returns (address token)
    {
        if (factory == address(0)) revert CommonErrorLibrary.InvalidToken();
        if (vaultId == 0) revert CommonErrorLibrary.InvalidVault();
        if (stQEUROTokenByVaultId[vaultId] != address(0)) revert CommonErrorLibrary.AlreadyInitialized();
        token = StakingYieldLibrary.registerToken(stQEUROTokenByVaultId, factory, vaultId, vaultName);
        stQEUROFactory = factory;

        emit StQEURORegistered(factory, vaultId, token, vaultName);
    }

    /**
     * @notice Credits harvested user yield into a specific stQEURO vault as real QEURO backing.
     * @dev Converts harvested user-side USDC into newly minted QEURO sent directly to the target stQEURO vault.
     *      No protocol yield fee applies; configured execution costs are paid from the yield.
     * @param vaultId Vault identifier whose stQEURO series receives the compounded yield.
     * @param usdcAmount Amount of harvested USDC allocated to users for this vault.
     * @return qeuroMinted Net QEURO minted into the stQEURO vault.
     * @custom:security Restricted to `YIELD_DISTRIBUTOR_ROLE`; validates oracle, collateralization, and vault bindings.
     * @custom:validation Reverts on zero amounts, invalid vault ids, invalid prices, or unsafe collateralization.
     * @custom:state-changes Updates price cache metadata, protocol USDC/QEURO accounting, and hedger synchronization state.
     * @custom:events Emits no direct event; downstream token mint/transfer events provide observability.
     * @custom:errors Reverts on invalid inputs, failed transfers, unsafe mint conditions, or hedger sync failure.
     * @custom:reentrancy Guarded by `nonReentrant`.
     * @custom:access Restricted to addresses with `YIELD_DISTRIBUTOR_ROLE`.
     * @custom:oracle Requires validated EUR/USD and fresh execution depth/capacity when pricing is enabled.
     */
    // slither-disable-next-line reentrancy-benign
    function creditVaultYield(uint256 vaultId, uint256 usdcAmount)
        external
        nonReentrant
        whenNotPaused
        onlyRole(YIELD_DISTRIBUTOR_ROLE)
        returns (uint256 qeuroMinted)
    {
        CommonValidationLibrary.validatePositiveAmount(usdcAmount);
        usdc.safeTransferFrom(msg.sender, address(this), usdcAmount);
        qeuroMinted = _creditVaultYield(vaultId, usdcAmount);
    }

    /**
     * @notice Credits already-held USDC into an stQEURO vault as freshly minted QEURO backing.
     * @dev Shared core used by `creditVaultYield` (after pulling USDC from the caller) and by
     *      `harvestAndDistributeVaultYield` (after realizing adapter yield into this contract).
     *      Assumes `usdcAmount` USDC is already held by this contract; performs no transfer-in.
     *      Reserves execution exposure before minting and excludes execution costs from reference backing.
     * @param vaultId Vault identifier whose stQEURO series receives the compounded yield.
     * @param usdcAmount Amount of already-held USDC to convert into stQEURO backing.
     * @return qeuroMinted Net QEURO minted into the stQEURO vault.
     * @custom:security Caller must enforce access control, pause, and reentrancy guards.
     * @custom:validation Reverts on invalid vault ids, empty share supply, invalid prices, or unsafe collateralization.
     * @custom:state-changes Updates price cache, totalUsdcHeld, totalMinted, hedger sync, and mints QEURO to the stQEURO vault.
     * @custom:events Emits no direct event; downstream token mint/transfer events provide observability.
     * @custom:errors Reverts on invalid inputs, failed transfers, unsafe mint conditions, or hedger sync failure.
     * @custom:reentrancy Must be invoked from a `nonReentrant` external entrypoint.
     * @custom:access Internal.
     * @custom:oracle Requires validated EUR/USD and fresh execution depth/capacity when pricing is enabled.
     */
    // slither-disable-next-line reentrancy-benign
    function _creditVaultYield(uint256 vaultId, uint256 usdcAmount) internal returns (uint256 qeuroMinted) {
        if (signedExecutionEnabled) SignedExecutionPricing(address(executionPricing)).requireContext(msg.sender);
        VaultYieldSettlementLibrary.Credit memory credit = VaultYieldSettlementLibrary.prepare(vaultId, usdcAmount, lastValidEurUsdPrice, lastPriceUpdateBlock);
        _commitPriceCache(credit.price, true);
        totalUsdcHeld += credit.backing;
        totalMinted += credit.quantity;
        VaultYieldSettlementLibrary.commit(usdcAmount, credit);
        return credit.quantity;
    }

    /**
     * @notice Retired annual-funding setter retained for selector compatibility.
     * @dev Always reverts; use setHedgerStakingYieldHaircutBps for the new percentage-of-yield policy.
     * @param newRateBps Unused legacy annual funding input.
     * @custom:security Existing governance restriction remains.
     * @custom:validation This setting is no longer supported.
     * @custom:state-changes None.
     * @custom:events None.
     * @custom:errors InvalidCondition or access-control failure.
     * @custom:reentrancy No external calls.
     * @custom:access GOVERNANCE_ROLE.
     * @custom:oracle None.
     */
    function setFundingRateAnnualBps(uint256 newRateBps) external view onlyRole(GOVERNANCE_ROLE) {
        newRateBps; // Retired selector retained for ABI compatibility; never reinterpret its units.
        revert CommonErrorLibrary.InvalidCondition();
    }

    /**
     * @notice Sets the recipient of the staking yield haircut.
     * @dev Nonzero hedger payouts require this recipient to be configured.
     * @param newRecipient New hedger yield recipient address.
     * @custom:security Restricted to `GOVERNANCE_ROLE`.
     * @custom:validation Reverts on the zero address.
     * @custom:state-changes Updates `hedgerYieldRecipient`.
     * @custom:events Emits `HedgerYieldRecipientUpdated`.
     * @custom:errors Reverts with `ZeroAddress` for an invalid recipient.
     * @custom:reentrancy No reentrancy-sensitive external calls.
     * @custom:access Governance-only.
     * @custom:oracle No oracle dependencies.
     */
    function setHedgerYieldRecipient(address newRecipient) external onlyRole(GOVERNANCE_ROLE) {
        if (newRecipient == address(0)) revert CommonErrorLibrary.ZeroAddress();
        address oldRecipient = hedgerYieldRecipient;
        hedgerYieldRecipient = newRecipient;
        emit HedgerYieldRecipientUpdated(oldRecipient, newRecipient);
    }

    /**
     * @notice Harvests yield and allocates it by the staking ratio, with a haircut on gross staking yield.
     * @dev The linked library snapshots ownership, realizes yield, routes USDC and records the keeper
     *      timestamp. The existing credit path converts the post-haircut staker allocation into QEURO.
     *      Allocation, execution admission and minting are one atomic operation.
     * @param vaultId Vault id whose adapter yield is harvested and distributed.
     * @custom:security Restricted to `YIELD_DISTRIBUTOR_ROLE`; protected by `nonReentrant` and pause.
     * @custom:validation Reverts when vault id is invalid/inactive or adapter is unset.
     * @custom:state-changes Updates the keeper harvest timestamp, protocol USDC/QEURO accounting, and stQEURO backing; moves USDC to the hedger recipient and treasury.
     * @custom:events Emits `VaultYieldDistributed`.
     * @custom:errors Reverts on invalid configuration, adapter failures, or unsafe credit conditions.
     * @custom:reentrancy Guarded by `nonReentrant`.
     * @custom:access Restricted to `YIELD_DISTRIBUTOR_ROLE`.
     * @custom:oracle Requires a fresh validated EUR/USD reference price.
     */
    // slither-disable-next-line reentrancy-benign
    function harvestAndDistributeVaultYield(uint256 vaultId)
        external
        nonReentrant
        whenNotPaused
        onlyRole(YIELD_DISTRIBUTOR_ROLE)
    {
        if (signedExecutionEnabled) SignedExecutionPricing(address(executionPricing)).requireContext(msg.sender);
        uint256 userShare = StakingYieldLibrary.harvestAndSplit(vaultId, lastYieldHarvestByVaultId);
        if (userShare > 0) _creditVaultYield(vaultId, userShare);
    }

    /// @notice Retired yield-fee validation error retained for ABI compatibility.
    error PercentageTooHigh();

    /// @notice Retained ABI error for staking recipients that have not initialized their share supply.
    /// @dev Emitted by the linked yield settlement library.
    error NotInitialized();

    /// @notice Retired hedger base (always zero) and staking haircut, in USDC (6 decimals).
    event VaultYieldBreakdown(uint256 indexed vaultId, uint256 hedgerBase, uint256 stakingYieldHaircut);
    /// @notice Governance changed the percentage of gross staking yield paid to the hedger.
    event HedgerStakingYieldHaircutUpdated(uint256 oldBps, uint256 newBps);

    /**
     * @notice Preview USDC distribution using the harvest-time staking ratio; call with eth_call.
     * @dev Non-view for ABI compatibility. No USDC is transferred.
     * @param vaultId Selected strategy.
     * @return split Estimated allocations before execution costs.
     * @custom:security Uses the same calculation and guards as harvest.
     * @custom:validation Active single funded strategy required. Conversion checks are separate.
     * @custom:state-changes None.
     * @custom:events None.
     * @custom:errors Propagates library validation errors.
     * @custom:reentrancy nonReentrant.
     * @custom:access Public.
     * @custom:oracle Fresh validated EUR/USD price.
     */
    function previewVaultYieldDistribution(uint256 vaultId) external nonReentrant returns (StakingYieldLibrary.Split memory split) {
        return StakingYieldLibrary.previewSplit(vaultId);
    }

    /**
     * @notice Configure the hedger percentage of gross earned staking yield (0 to 100%).
     * @dev The only configurable deduction from harvested staking yield; never deducts principal.
     * @param newBps Basis points, where 200 means 2% of earned yield.
     * @custom:security Governance only.
     * @custom:validation At most 10,000 bps.
     * @custom:state-changes Updates haircut setting.
     * @custom:events HedgerStakingYieldHaircutUpdated.
     * @custom:errors AboveLimit or access-control failure.
     * @custom:reentrancy No external calls.
     * @custom:access GOVERNANCE_ROLE.
     * @custom:oracle None.
     */
    function setHedgerStakingYieldHaircutBps(uint256 newBps) external onlyRole(GOVERNANCE_ROLE) {
        if (newBps > 10_000) revert CommonErrorLibrary.AboveLimit();
        emit HedgerStakingYieldHaircutUpdated(hedgerStakingYieldHaircutBps, newBps);
        hedgerStakingYieldHaircutBps = newBps;
    }

    /**
     * @notice Read staking-yield distribution settings and the keeper's last-harvest timestamp.
     * @dev Available from version 1.4.0; the retired annual funding rate is not returned here.
     * @param vaultId Strategy identifier.
     * @return haircutBps Percentage of earned staking yield in basis points.
     * @return hedgerRecipient Configured USDC recipient.
     * @return lastHarvest Last successful harvest timestamp.
     * @custom:security Read-only.
     * @custom:validation None.
     * @custom:state-changes None.
     * @custom:events None.
     * @custom:errors None.
     * @custom:reentrancy View only.
     * @custom:access Public.
     * @custom:oracle None.
     */
    function yieldDistributionConfig(uint256 vaultId) external view returns (uint256 haircutBps, address hedgerRecipient, uint256 lastHarvest) {
        return (hedgerStakingYieldHaircutBps, hedgerYieldRecipient, lastYieldHarvestByVaultId[vaultId]);
    }

    /**
     * @notice Returns the yield-distribution configuration for a vault id.
     * @dev Single read replacing the per-field getters to keep the contract under the EIP-170 limit.
     * @param vaultId Vault id to query.
     * @return fundingRateBps Always zero: annual funding is retired.
     * @return hedgerRecipient Configured hedger recipient; zero is not a treasury fallback.
     * @return lastHarvest Timestamp of the last harvest+distribute for the vault id.
     * @custom:security Read-only helper.
     * @custom:validation No input validation required.
     * @custom:state-changes None.
     * @custom:events None.
     * @custom:errors None.
     * @custom:reentrancy Not applicable - view function.
     * @custom:access Public view.
     * @custom:oracle No oracle dependencies.
     */
    function harvestConfig(uint256 vaultId)
        external
        view
        returns (uint256 fundingRateBps, address hedgerRecipient, uint256 lastHarvest)
    {
        return (0, hedgerYieldRecipient, lastYieldHarvestByVaultId[vaultId]);
    }

    /**
     * @notice Deploys held USDC principal into a configured external vault adapter.
     * @dev Operator flow for moving idle vault USDC into yield-bearing adapters.
     * @param vaultId Target vault id.
     * @param usdcAmount USDC amount to deploy (6 decimals).
     * @custom:security Restricted to `VAULT_OPERATOR_ROLE`; protected by `nonReentrant`.
     * @custom:validation Reverts on zero amount, insufficient held liquidity, invalid vault id, or unset adapter.
     * @custom:state-changes Decreases `totalUsdcHeld`, increases per-vault and global external principal trackers.
     * @custom:events Emits `UsdcDeployedToExternalVault`.
     * @custom:errors Reverts on invalid inputs, accounting constraints, or adapter failures.
     * @custom:reentrancy Guarded by `nonReentrant`.
     * @custom:access Vault-operator role.
     * @custom:oracle No direct oracle dependency.
     */
    function deployUsdcToVault(uint256 vaultId, uint256 usdcAmount) external nonReentrant onlyRole(VAULT_OPERATOR_ROLE) {
        CommonValidationLibrary.validatePositiveAmount(usdcAmount);
        if (totalUsdcHeld < usdcAmount) revert CommonErrorLibrary.InsufficientBalance();
        if (vaultId == 0 || !stakingVaultActiveById[vaultId]) revert CommonErrorLibrary.InvalidVault();
        IExternalStakingVault adapter = stakingVaultAdapterById[vaultId];
        if (address(adapter) == address(0)) revert CommonErrorLibrary.ZeroAddress();
        // Only deploy principal into a vault that is counted as collateral and reachable by
        // the withdrawal path (in redemption priority, or the default when priority is empty).
        _requireInRedemptionSet(vaultId);

        unchecked {
            totalUsdcHeld -= usdcAmount;
            principalUsdcByVaultId[vaultId] += usdcAmount;
            totalUsdcInExternalVaults += usdcAmount;
        }

        usdc.safeIncreaseAllowance(address(adapter), usdcAmount);
        uint256 sharesReceived = adapter.depositUnderlying(usdcAmount);
        if (sharesReceived == 0) revert CommonErrorLibrary.InvalidAmount();

        emit UsdcDeployedToExternalVault(vaultId, usdcAmount, principalUsdcByVaultId[vaultId]);
    }

    /**
     * @notice Returns current exposure snapshot for a vault id.
     * @dev Provides adapter address, active flag, tracked principal, and the adapter underlying read.
     * @param vaultId Vault id to query.
     * @return adapter Adapter address mapped to vault id.
     * @return active Whether vault id is active.
     * @return principalTracked Principal tracked locally for vault id.
     * @return currentUnderlying Current underlying balance from the adapter (0 when no adapter set).
     * @custom:security Read-only helper.
     * @custom:validation No additional validation; unknown ids return zeroed/default values.
     * @custom:state-changes No state changes.
     * @custom:events No events emitted.
     * @custom:errors Propagates a reverting adapter `totalUnderlying()` read (fail-closed).
     * @custom:reentrancy Not applicable for view function.
     * @custom:access Public view.
     * @custom:oracle No oracle dependencies.
     */
    function getVaultExposure(uint256 vaultId)
        external
        view
        returns (address adapter, bool active, uint256 principalTracked, uint256 currentUnderlying)
    {
        IExternalStakingVault adapterContract = stakingVaultAdapterById[vaultId];
        adapter = address(adapterContract);
        active = stakingVaultActiveById[vaultId];
        principalTracked = principalUsdcByVaultId[vaultId];
        currentUnderlying = _adapterUnderlying(adapterContract);
    }

    /**
     * @notice Withdraws requested USDC from external vault adapters following priority ordering.
     * @dev Iterates resolved priority list until amount is fully satisfied or reverts on shortfall.
     * @param usdcAmount Total USDC amount to source from external vaults.
     * @return usdcWithdrawn Total USDC withdrawn from adapters.
     * @custom:security Internal liquidity-sourcing helper for guarded redeem flows.
     * @custom:validation Reverts with `InsufficientBalance` if aggregate withdrawals cannot satisfy request.
     * @custom:state-changes Updates per-vault and global principal trackers via delegated withdrawal helper.
     * @custom:events Emits per-vault withdrawal events from delegated helper.
     * @custom:errors Reverts on insufficient liquidity or adapter withdrawal mismatch.
     * @custom:reentrancy Internal helper; downstream adapter calls are performed in controlled flow.
     * @custom:access Internal helper.
     * @custom:oracle No oracle dependencies.
     */
    function _withdrawUsdcFromExternalVaults(uint256 usdcAmount) internal returns (uint256 usdcWithdrawn) {
        usdcWithdrawn = StakingYieldLibrary.withdrawPrincipal(
            stakingVaultAdapterById, stakingVaultActiveById, principalUsdcByVaultId,
            _resolveWithdrawalPriority(), usdcAmount, usdc
        );
        totalUsdcInExternalVaults -= usdcWithdrawn;
    }

    /**
     * @notice Resolves external-vault withdrawal priority list.
     * @dev Uses explicit `redemptionPriorityVaultIds` when configured, otherwise falls back to default vault id.
     * @return priority Ordered vault ids to use for withdrawal sourcing.
     * @custom:security Internal read helper.
     * @custom:validation Reverts if neither explicit priority nor default vault is available.
     * @custom:state-changes No state changes.
     * @custom:events No events emitted.
     * @custom:errors Reverts with `InsufficientBalance` when no usable routing exists.
     * @custom:reentrancy Not applicable for view helper.
     * @custom:access Internal helper.
     * @custom:oracle No oracle dependencies.
     */
    function _resolveWithdrawalPriority() internal view returns (uint256[] memory priority) {
        priority = redemptionPriorityVaultIds;
        if (priority.length > 0) return priority;

        uint256 defaultVaultId = defaultStakingVaultId;
        if (defaultVaultId == 0) revert CommonErrorLibrary.InsufficientBalance();

        priority = new uint256[](1);
        priority[0] = defaultVaultId;
    }


    

    /**
     * @notice Withdraws accumulated protocol fees
     * 
     * @param to Destination address for the fees
     * 
     * @dev Fees accumulate during minting and redemptions
      * @custom:security Validates input parameters and enforces security checks
      * @custom:validation Validates input parameters and business logic constraints
      * @custom:state-changes Updates contract state variables
      * @custom:events Emits relevant events for state changes
      * @custom:errors Throws custom errors for invalid conditions
      * @custom:reentrancy Not protected by a reentrancy guard
      * @custom:access Restricted to authorized roles
      * @custom:oracle Not applicable - no oracle dependency
     */
    function withdrawProtocolFees(address to) external onlyRole(GOVERNANCE_ROLE) {
        VaultCollateralLibrary.withdrawFees(usdc, to, totalUsdcHeld);
    }

    // =============================================================================
    // HEDGER POOL INTEGRATION - Functions for unified USDC liquidity management
    // =============================================================================

    /**
     * @notice Adds hedger USDC deposit to vault's total USDC reserves
     * @dev Called by HedgerPool when hedgers open positions to unify USDC liquidity
     * @param usdcAmount Amount of USDC deposited by hedger (6 decimals)
     * @custom:security Validates caller is HedgerPool contract and amount is positive
     * @custom:validation Validates amount > 0 and caller is authorized HedgerPool
     * @custom:state-changes Updates totalUsdcHeld with hedger deposit amount
     * @custom:events Emits HedgerDepositAdded with deposit details
     * @custom:errors Throws "Vault: Only HedgerPool can call" if caller is not HedgerPool
     * @custom:errors Throws "Vault: Amount must be positive" if amount is zero
     * @custom:reentrancy Protected by nonReentrant modifier
     * @custom:access Restricted to HedgerPool contract only
     * @custom:oracle No oracle dependencies
     */
    function addHedgerDeposit(uint256 usdcAmount) external nonReentrant {
        if (msg.sender != address(hedgerPool)) revert CommonErrorLibrary.NotAuthorized();
        CommonValidationLibrary.validatePositiveAmount(usdcAmount);
        
        // Update vault's total USDC reserves
        unchecked {
            totalUsdcHeld += usdcAmount;
        }
        
        emit HedgerDepositAdded(msg.sender, usdcAmount, totalUsdcHeld);
    }

    /**
     * @notice Withdraws hedger USDC deposit from vault's reserves
     * @dev Called by HedgerPool when hedgers close positions to return their deposits
     * @param hedger Address of the hedger receiving the USDC
     * @param usdcAmount Amount of USDC to withdraw (6 decimals)
     * @custom:security Validates caller is HedgerPool, amount is positive, and sufficient reserves
     * @custom:validation Validates amount > 0, caller is authorized, and totalUsdcHeld >= amount
     * @custom:state-changes Updates totalUsdcHeld and transfers USDC to hedger
     * @custom:events Emits HedgerDepositWithdrawn with withdrawal details
     * @custom:errors Throws "Vault: Only HedgerPool can call" if caller is not HedgerPool
     * @custom:errors Throws "Vault: Amount must be positive" if amount is zero
     * @custom:errors Throws "Vault: Insufficient USDC reserves" if not enough USDC available
     * @custom:reentrancy Protected by nonReentrant modifier
     * @custom:access Restricted to HedgerPool contract only
     * @custom:oracle No oracle dependencies
     */
    // SECURITY: Protected by nonReentrant modifier; external calls to configured adapters
    function withdrawHedgerDeposit(address hedger, uint256 usdcAmount) external nonReentrant {
        if (msg.sender != address(hedgerPool)) revert CommonErrorLibrary.NotAuthorized();
        CommonValidationLibrary.validatePositiveAmount(usdcAmount);
        if (hedger == address(0)) revert CommonErrorLibrary.InvalidAddress();
        
        // Check if total available USDC (vault + Aave) is sufficient
        uint256 totalAvailable = _getTotalCollateralWithAccruedYield();
        if (totalAvailable < usdcAmount) revert CommonErrorLibrary.InsufficientBalance();

        uint256 externalWithdrawalAmount = _planExternalVaultWithdrawal(usdcAmount);
        uint256 externalWithdrawn;
        if (externalWithdrawalAmount > 0) {
            externalWithdrawn = _withdrawUsdcFromExternalVaults(externalWithdrawalAmount);
        }
        uint256 projectedHeld = totalUsdcHeld + externalWithdrawn;
        if (projectedHeld < usdcAmount) revert CommonErrorLibrary.InsufficientBalance();
        totalUsdcHeld = projectedHeld - usdcAmount;

        // INTERACTIONS
        usdc.safeTransfer(hedger, usdcAmount);
        
        emit HedgerDepositWithdrawn(hedger, usdcAmount, totalUsdcHeld);
    }

    /**
     * @notice Gets the total USDC available (vault + Aave)
     * @dev Returns total USDC that can be used for withdrawals/redemptions
     * @return uint256 Total USDC available (vault + Aave) (6 decimals)
     * @custom:security No security validations required - view function
     * @custom:validation No input validation required - view function
     * @custom:state-changes No state changes - view function only
     * @custom:events No events emitted
     * @custom:errors No errors thrown
     * @custom:reentrancy Not applicable - view function
     * @custom:access Public access - anyone can query total USDC available
     * @custom:oracle No oracle dependencies
     */
    function getTotalUsdcAvailable() external view returns (uint256) {
        return _getTotalCollateralWithAccruedYield();
    }

    // =============================================================================
    // INTERNAL FUNCTIONS - Internal validation functions
    // =============================================================================

    /**
     * @notice Refreshes the deviation-baseline price cache to the current valid oracle price
     * @dev PERMISSIONLESS. The cache baseline only ever advances to a price the oracle itself
     *      reports as valid (this reverts on `!isValid`), so anyone (e.g. a keeper) can re-baseline
     *      during a sharp EUR move to clear the vault's 2% deviation guard and restore mint/redeem
     *      availability without waiting on a governance multisig. It cannot commit a manipulated or
     *      stale price — the oracle's own bounds / staleness / circuit-breaker checks gate validity.
     *      Tradeoff: this removes the governance-in-the-loop pause on the vault's SECONDARY deviation
     *      circuit; the oracle adapter's validity remains the primary protection layer.
     * @custom:security Permissionless; only commits an oracle-validated price; nonReentrant.
     * @custom:validation Validates oracle price is valid before updating cache
     * @custom:state-changes Updates lastValidEurUsdPrice, lastPriceUpdateBlock, and lastPriceUpdateTime
     * @custom:events Emits PriceCacheUpdated event
     * @custom:errors Reverts if oracle price is invalid
     * @custom:reentrancy Protected by nonReentrant
     * @custom:access Public - callable by anyone
     * @custom:oracle Requires valid oracle price
     */
    // SECURITY: Protected by nonReentrant modifier; external call to trusted Oracle contract
    function updatePriceCache() external nonReentrant {
        // Cache old price before external call
        uint256 oldPrice = lastValidEurUsdPrice;
        
        // Get new oracle price
        (uint256 eurUsdPrice, bool isValid) = oracle.getEurUsdPrice();
        if (!isValid) revert CommonErrorLibrary.InvalidOraclePrice();

        this._applyPriceCacheUpdate(oldPrice, eurUsdPrice);
    }

    /**
     * @notice Applies a validated price cache update
     * @dev Commit-phase helper called via explicit self-call from `updatePriceCache`.
     * @param oldPrice Previous cached EUR/USD price
     * @param eurUsdPrice New validated EUR/USD price
     * @custom:security Restricted by `onlySelf`
     * @custom:validation Assumes caller already validated oracle output
     * @custom:state-changes Updates `lastValidEurUsdPrice`, `lastPriceUpdateBlock`, and `lastPriceUpdateTime`
     * @custom:events Emits `PriceCacheUpdated`
     * @custom:errors None
     * @custom:reentrancy No external calls
     * @custom:access External self-call entrypoint only
     * @custom:oracle No direct oracle reads (uses pre-validated input)
     */
    function _applyPriceCacheUpdate(uint256 oldPrice, uint256 eurUsdPrice) external onlySelf {
        // EFFECTS - Update all state before emitting event.
        _commitPriceCache(eurUsdPrice, true);
        emit PriceCacheUpdated(oldPrice, eurUsdPrice, block.number);
    }

    /**
     * @notice Commits the validated EUR/USD price-cache fields used for flash-loan/deviation protection.
     * @dev Consolidates the repeated cache-write pattern shared by the mint, redeem, liquidation, and
     *      yield-crediting commit paths plus the governance cache setters. Refreshes the timestamp only
     *      when the supplied price is valid (commit/governance callers pass `true` for already-validated
     *      prices). Replaces the former `_updatePriceTimestamp` helper.
     * @param eurUsdPrice Validated EUR/USD price to cache (18 decimals).
     * @param isValidPrice Whether the price is valid; when true, refreshes `lastPriceUpdateTime`.
     * @custom:security Writes only price-cache bookkeeping fields; callers enforce price validation.
     * @custom:validation Assumes the caller already validated the supplied price.
     * @custom:state-changes Updates lastPriceUpdateBlock, lastValidEurUsdPrice, and (if valid) lastPriceUpdateTime.
     * @custom:events No events emitted.
     * @custom:errors No errors thrown.
     * @custom:reentrancy Not protected - internal function only.
     * @custom:access Internal function - no access restrictions.
     * @custom:oracle No oracle dependencies.
     */
    function _commitPriceCache(uint256 eurUsdPrice, bool isValidPrice) internal {
        lastPriceUpdateBlock = block.number;
        lastValidEurUsdPrice = eurUsdPrice;
        if (isValidPrice) {
            lastPriceUpdateTime = _protocolTime();
        }
    }

    /**
     * @notice Computes aggregate external-vault collateral, valued loss-aware per position.
     * @dev Sums `min(principalUsdcByVaultId[id], adapter.totalUnderlying())` over the redemption
     *      set (see `_externalVaultCollateral`). Fails closed on an adapter read failure.
     * @return externalCollateral Total external collateral balance in USDC units.
     * @custom:security Internal read helper; performs staticcalls to configured adapters.
     * @custom:validation Per-position value is capped at the live adapter underlying.
     * @custom:state-changes No state changes.
     * @custom:events No events emitted.
     * @custom:errors Propagates a reverting adapter `totalUnderlying()` read (fail-closed).
     * @custom:reentrancy Not applicable for view helper.
     * @custom:access Internal helper.
     * @custom:oracle No oracle dependencies.
     */
    function _getExternalVaultCollateralBalance() internal view returns (uint256 externalCollateral) {
        return VaultCollateralLibrary.collateral(stakingVaultAdapterById, principalUsdcByVaultId, redemptionPriorityVaultIds, defaultStakingVaultId);
    }

    /**
     * @notice Loss-aware USDC value of one external vault position: min(principal, adapterUnderlying).
     * @dev The principal cap keeps unharvested yield out of redemption backing; the underlying cap
     *      reflects an ERC-4626 share-price loss immediately. Shares the adapter read with
     *      `getVaultExposure` via `_adapterUnderlying`.
     * @param vaultId External staking vault id.
     * @return value Loss-aware collateral contribution for the vault id, in USDC (6 decimals).
     * @custom:security Read-only helper; performs a staticcall to the adapter.
     * @custom:validation Returns 0 for a zero-principal vault.
     * @custom:state-changes None.
     * @custom:events None.
     * @custom:errors Propagates a reverting adapter `totalUnderlying()` read (fail-closed).
     * @custom:reentrancy Not applicable for view helper.
     * @custom:access Internal helper.
     * @custom:oracle No oracle dependencies.
     */
    function _externalVaultCollateral(uint256 vaultId) internal view returns (uint256 value) {
        uint256 principal = principalUsdcByVaultId[vaultId];
        if (principal == 0) return 0;
        uint256 underlying = _adapterUnderlying(stakingVaultAdapterById[vaultId]);
        return underlying < principal ? underlying : principal;
    }

    /**
     * @notice Reads an adapter's live `totalUnderlying()`, or 0 when no adapter is configured.
     * @dev Shared by `_externalVaultCollateral` (collateral accounting) and `getVaultExposure`
     *      (reporting) so the adapter read exists once. Intentionally NOT wrapped in try/catch: a
     *      failed read fails closed rather than masking a loss as intact principal. Standard
     *      ERC-4626 adapters do not revert on this view.
     * @param adapter External staking vault adapter (may be the zero adapter).
     * @return underlying Adapter underlying USDC value, or 0 when the adapter is unset.
     * @custom:security Read-only helper; performs a staticcall to the adapter.
     * @custom:validation Returns 0 when the adapter is unset.
     * @custom:state-changes None.
     * @custom:events None.
     * @custom:errors Propagates a reverting adapter `totalUnderlying()` read (fail-closed).
     * @custom:reentrancy Not applicable for view helper.
     * @custom:access Internal helper.
     * @custom:oracle No oracle dependencies.
     */
    function _adapterUnderlying(IExternalStakingVault adapter) internal view returns (uint256 underlying) {
        return address(adapter) == address(0) ? 0 : adapter.totalUnderlying();
    }

    /**
     * @notice Returns whether a vault id belongs to the redemption set used for collateral counting.
     * @dev Mirrors EXACTLY the membership notion of `_getExternalVaultCollateralBalance` and
     *      `_resolveWithdrawalPriority`: a vault is in the set iff it appears in
     *      `redemptionPriorityVaultIds`, or (when that list is empty) it is the non-zero
     *      `defaultStakingVaultId`. Deployment is gated on this so principal can only ever land in
     *      a vault that is both counted as collateral and reachable by the withdrawal path.
     * @param vaultId Vault id to test.
     * @return inSet True when the vault id is counted/withdrawable.
     * @custom:security Internal read helper.
     * @custom:validation No input validation.
     * @custom:state-changes None.
     * @custom:events None.
     * @custom:errors None.
     * @custom:reentrancy Not applicable for view helper.
     * @custom:access Internal helper.
     * @custom:oracle No oracle dependencies.
     */
    function _isInRedemptionSet(uint256 vaultId) internal view returns (bool inSet) {
        return VaultCollateralLibrary.inSet(redemptionPriorityVaultIds, defaultStakingVaultId, vaultId);
    }

    /**
     * @notice Reverts unless the vault id is in the redemption set (counted + withdrawable).
     * @dev Used to gate external-vault deployment so collateral counting, withdrawal capacity, and
     *      deployed principal stay in lockstep. A vault that is active but absent from
     *      the redemption priority/default set would otherwise hold principal that is excluded from
     *      collateral and unreachable by the withdrawal path, stranding funds in liquidation.
     * @param vaultId Vault id being deployed to.
     * @custom:security Internal guard.
     * @custom:validation Reverts with `InvalidVault` when the vault id is outside the redemption set.
     * @custom:state-changes None.
     * @custom:events None.
     * @custom:errors Reverts with `CommonErrorLibrary.InvalidVault`.
     * @custom:reentrancy Not applicable for view helper.
     * @custom:access Internal helper.
     * @custom:oracle No oracle dependencies.
     */
    function _requireInRedemptionSet(uint256 vaultId) internal view {
        if (!_isInRedemptionSet(vaultId)) revert CommonErrorLibrary.InvalidVault();
    }

    /**
     * @notice Returns total principal-backed collateral (held USDC + tracked external principal).
     * @dev Sum of `totalUsdcHeld` and `_getExternalVaultCollateralBalance()`. Despite the legacy
     *      name, this intentionally EXCLUDES unharvested external-vault yield: the
     *      value equals what redemption/withdrawal can actually source, so collateral counting and
     *      withdrawal capacity stay consistent. Harvested yield is routed to stQEURO holders.
     * @return Total collateral in USDC units.
     * @custom:security Internal read helper.
     * @custom:validation No input validation required.
     * @custom:state-changes No state changes.
     * @custom:events No events emitted.
     * @custom:errors Propagates unexpected view-read errors.
     * @custom:reentrancy Not applicable for view helper.
     * @custom:access Internal helper.
     * @custom:oracle No direct oracle dependency.
     */
    function _getTotalCollateralWithAccruedYield() internal view returns (uint256) {
        return totalUsdcHeld + _getExternalVaultCollateralBalance();
    }

    /**
     * @notice Routes protocol fees between HedgerPool reserve and FeeCollector at source.
     * @dev Splits fee flow using `hedgerRewardFeeSplit` and transfers shares to each destination.
     * @param fee Total fee amount in USDC (6 decimals).
     * @param sourceType Source tag passed through to FeeCollector accounting.
     * @custom:security Validates required dependency addresses before routing each share.
     * @custom:validation No-op when `fee == 0`; reverts on unset required destinations.
     * @custom:state-changes Increases allowances and forwards fee shares to HedgerPool/FeeCollector.
     * @custom:events Emits `ProtocolFeeRouted`.
     * @custom:errors Reverts when HedgerPool/FeeCollector dependencies are unset for non-zero shares.
     * @custom:reentrancy Internal function; external calls are to configured protocol dependencies.
     * @custom:access Internal helper.
     * @custom:oracle No oracle interaction.
     */
    function _routeProtocolFees(uint256 fee, string memory sourceType) internal {
        ExecutionPricingLibrary.routeFees(usdc, fee, hedgerRewardFeeSplit, hedgerPool, feeCollector, sourceType);
    }

    
    /**
     * @notice Calculates the current protocol collateralization ratio.
     * @dev Formula: `CR = (TotalCollateral / BackingRequirement) * 1e20`
     *
     * Where:
     * - `TotalCollateral = totalUsdcHeld + currentAaveCollateral` (includes accrued Aave yield when available)
     * - `BackingRequirement = QEUROSupply * cachedEurUsdPrice / 1e30` (USDC value of outstanding debt)
     *
     * Returns ratio in 18-decimal percentage format:
     * - `100% = 1e20`
     * - `101% = 1.01e20`
     *
     * @return ratio Current collateralization ratio in 18-decimal percentage format
     * @custom:security View function using cached price and current collateral state
     * @custom:validation Returns 0 if pools are unset, supply is 0, or price cache is uninitialized
     * @custom:state-changes None
     * @custom:events None
     * @custom:errors None
     * @custom:reentrancy Not applicable - view function
     * @custom:access Public - anyone can check collateralization ratio
     * @custom:oracle Uses cached oracle price (`lastValidEurUsdPrice`)
     */
    function getProtocolCollateralizationRatio() public view returns (uint256 ratio) {
        return _getProtocolCollateralizationRatioAtPrice(lastValidEurUsdPrice);
    }

    /**
     * @notice Calculates protocol collateralization ratio using a supplied EUR/USD price.
     * @dev Used by redemption routing so the liquidation decision and payout share one validated price.
     * @param eurUsdPrice EUR/USD price to value QEURO debt, in 18 decimals.
     * @return ratio Collateralization ratio in 18-decimal percentage format.
     * @custom:security Internal helper using caller-supplied validated oracle price.
     * @custom:validation Returns 0 if pools are unset, supply is 0, price is 0, or backing is 0.
     * @custom:state-changes None.
     * @custom:events None.
     * @custom:errors None.
     * @custom:reentrancy Not applicable - view function.
     * @custom:access Internal.
     * @custom:oracle Uses supplied oracle price.
     */
    function _getProtocolCollateralizationRatioAtPrice(uint256 eurUsdPrice) internal view returns (uint256 ratio) {
        // Check if both HedgerPool and UserPool are set
        if (address(hedgerPool) == address(0) || address(userPool) == address(0)) {
            return 0;
        }

        return ExecutionPricingLibrary.collateralizationRatio(IERC20(address(qeuro)), eurUsdPrice);
    }
    
    /**
     * @notice Checks if minting is allowed based on the CACHED collateralization ratio
     * @dev ADVISORY / OBSERVABILITY ONLY. Evaluates the mint gate against the cached EUR/USD price
     *      (`lastValidEurUsdPrice`), which can lag the live oracle price by up to the configured 2%
     *      deviation guard. The BINDING mint decision is enforced inside the mint flow via
     *      `_enforceMintEligibility(eurUsdPrice)` using the live oracle price, so off-chain callers
     *      of this view may briefly disagree with whether a mint would actually succeed.
     * @return canMint Whether minting is currently allowed at the cached price
     * @custom:security Validates input parameters and enforces security checks
     * @custom:validation Validates input parameters and business logic constraints
     * @custom:state-changes No state changes - view function
     * @custom:events No events emitted - view function
     * @custom:errors No errors thrown - safe view function
     * @custom:reentrancy Not applicable - view function
     * @custom:access Public - anyone can check minting status
     * @custom:oracle Uses cached oracle price (`lastValidEurUsdPrice`)
     */
    function canMint() public view returns (bool) {
        return _canMintAtPrice(lastValidEurUsdPrice);
    }

    /**
     * @notice Evaluates mint eligibility using a supplied EUR/USD price.
     * @dev Shared by the cached `canMint()` view and the live-price binding gate
     *      `_enforceMintEligibility`. The `lastValidEurUsdPrice == 0` guard enforces the
     *      invariant that the price cache is bootstrapped before any mint, independent
     *      of which price values the collateralization ratio.
     * @param eurUsdPrice EUR/USD price used to value QEURO debt for the CR check (18 decimals).
     * @return allowed Whether minting is permitted at the supplied price.
     * @custom:security Internal helper using caller-supplied price.
     * @custom:validation Requires bootstrapped cache, active hedger, and either dust-only supply or CR >= mint threshold.
     * @custom:state-changes None.
     * @custom:events None.
     * @custom:errors None - returns boolean flag.
     * @custom:reentrancy Not applicable - view function.
     * @custom:access Internal.
     * @custom:oracle Uses supplied oracle price.
     */
    function _canMintAtPrice(uint256 eurUsdPrice) internal view returns (bool allowed) {
        // Minting requires initialized cached oracle price.
        if (lastValidEurUsdPrice == 0) return false;
        // Safeguard: require configured and active single hedger before minting.
        if (address(hedgerPool) == address(0) || !hedgerPool.hasActiveHedger()) return false;

        uint256 currentQeuroSupply = qeuro.totalSupply();
        // Redemption/unstake round-down can strand unredeemable supply in a zero-share stQEURO
        // vault. Treat that bounded residue as an empty bootstrap state here; the projected-CR
        // guard that follows in every mint path still includes every wei of existing supply.
        if (currentQeuroSupply <= QEURO_DUST_THRESHOLD) {
            return true;
        }

        uint256 currentRatio = _getProtocolCollateralizationRatioAtPrice(eurUsdPrice);
        return currentRatio >= minCollateralizationRatioForMinting;
    }
    
    /**
     * @notice Pure view variant of getProtocolCollateralizationRatio using cached oracle price.
     * @dev Delegates to `getProtocolCollateralizationRatio()` and performs no state refresh.
     * @return ratio Current collateralization ratio in 1e18-scaled percentage format.
     * @custom:security View-only wrapper.
     * @custom:validation Inherits validation/fallback behavior from delegated function.
     * @custom:state-changes None - view function.
     * @custom:events None.
     * @custom:errors None.
     * @custom:reentrancy Not applicable - view function.
     * @custom:access Public.
     * @custom:oracle Uses cached oracle price.
     */
    /**
     * @notice Seeds the oracle price cache so minting checks have a baseline.
     * @dev Governance MUST call this once immediately after deployment, before any user mints.
     *      Uses an explicit bootstrap price to avoid external oracle interaction in this state-changing call.
     * @param initialEurUsdPrice Initial EUR/USD price in 18 decimals.
     * @custom:security Restricted to governance.
     * @custom:validation Requires `initialEurUsdPrice > 0`.
     * @custom:state-changes Sets `lastValidEurUsdPrice`, `lastPriceUpdateBlock`, and `lastPriceUpdateTime`.
     * @custom:events Emits `PriceCacheUpdated`.
     * @custom:errors Reverts when price is zero or cache is already initialized.
     * @custom:reentrancy Not applicable - no external callbacks.
     * @custom:access Restricted to `GOVERNANCE_ROLE`.
     * @custom:oracle Bootstrap input should come from governance/oracle process.
     */
    function initializePriceCache(uint256 initialEurUsdPrice) external onlyRole(GOVERNANCE_ROLE) {
        if (initialEurUsdPrice == 0) revert CommonErrorLibrary.InvalidAmount();
        if (lastValidEurUsdPrice != 0) revert CommonErrorLibrary.NoChangeDetected();

        _commitPriceCache(initialEurUsdPrice, true);
        emit PriceCacheUpdated(0, initialEurUsdPrice, block.number);
    }

    /**
     * @notice Checks if liquidation should be triggered based on the CACHED collateralization ratio
     * @dev ADVISORY / OBSERVABILITY ONLY. Evaluates against the cached EUR/USD price
     *      (`lastValidEurUsdPrice`), which can lag the live oracle price by up to the configured 2%
     *      deviation guard, so this may briefly disagree with live redemption routing near the
     *      threshold. The authoritative liquidation decision is made inside `redeemQEURO` using the
     *      live oracle price; for an authoritative live check use `shouldTriggerLiquidationLive()`.
     *      Mirrors `redeemQEURO` routing semantics: true only when `0 < CR <= criticalCollateralizationRatio`
     *      (a zero ratio means uninitialized/empty protocol, which is not a liquidation state).
     * @return shouldLiquidate Whether liquidation should be triggered at the cached price
     * @custom:security View function - no state changes
     * @custom:validation No input validation required - safe view function
     * @custom:state-changes No state changes - view function
     * @custom:events No events emitted - view function
     * @custom:errors No errors thrown - safe view function
     * @custom:reentrancy Not applicable - view function
     * @custom:access Public - anyone can check liquidation status
     * @custom:oracle Uses cached oracle price (`lastValidEurUsdPrice`)
     */
    function shouldTriggerLiquidation() public view returns (bool shouldLiquidate) {
        uint256 currentRatio = getProtocolCollateralizationRatio();
        shouldLiquidate = currentRatio > 0 && currentRatio <= criticalCollateralizationRatio;
    }

    /**
     * @notice Authoritative live-price check for whether the protocol is in liquidation territory.
     * @dev Reads the live EUR/USD price from the oracle and applies the same routing decision used by
     *      `redeemQEURO` (`0 < CR <= criticalCollateralizationRatio`). Non-`view` because the oracle
     *      EUR/USD getter is non-`view` at the `IOracle` interface level; off-chain consumers should
     *      call via `eth_call`/`staticCall` (no protocol state is mutated by this function).
     * @return shouldLiquidate True if the protocol is at/below the critical ratio at the live price.
     * @return collateralizationRatio Current collateralization ratio in 18-decimal percentage format (1e20 = 100%).
     * @custom:security Read-only intent; performs no protocol state changes.
     * @custom:validation Reverts if the oracle EUR/USD price is invalid.
     * @custom:state-changes None in this contract.
     * @custom:events No events emitted.
     * @custom:errors Reverts with `InvalidOraclePrice` when the oracle price is invalid.
     * @custom:reentrancy No protocol state changes; single external oracle read.
     * @custom:access Public - anyone can check live liquidation status.
     * @custom:oracle Requires a fresh, valid live EUR/USD oracle price.
     */
    function shouldTriggerLiquidationLive()
        external
        returns (bool shouldLiquidate, uint256 collateralizationRatio)
    {
        (uint256 eurUsdPrice, bool isValid) = oracle.getEurUsdPrice();
        if (!isValid) revert CommonErrorLibrary.InvalidOraclePrice();
        collateralizationRatio = _getProtocolCollateralizationRatioAtPrice(eurUsdPrice);
        shouldLiquidate = collateralizationRatio > 0 && collateralizationRatio <= criticalCollateralizationRatio;
    }

    // =============================================================================
    // EMERGENCY FUNCTIONS - Emergency functions
    // =============================================================================

    /**
     * @notice Pauses all vault operations
     * 
     * @dev When paused:
     *      - No mint/redeem possible
     *      - Read functions still active
      * @custom:security Validates input parameters and enforces security checks
      * @custom:validation Validates input parameters and business logic constraints
      * @custom:state-changes Updates contract state variables
      * @custom:events Emits relevant events for state changes
      * @custom:errors Throws custom errors for invalid conditions
      * @custom:reentrancy Not protected by a reentrancy guard
      * @custom:access Restricted to authorized roles
      * @custom:oracle Not applicable - no oracle dependency
     */
    function pause() external onlyRole(EMERGENCY_ROLE) {
        _pause();
    }

    /**
     * @notice Unpauses and resumes operations
     * @dev Resumes all vault operations after emergency pause
      * @custom:security Validates input parameters and enforces security checks
      * @custom:validation Validates input parameters and business logic constraints
      * @custom:state-changes Updates contract state variables
      * @custom:events Emits relevant events for state changes
      * @custom:errors Throws custom errors for invalid conditions
      * @custom:reentrancy Not protected by a reentrancy guard
      * @custom:access Restricted to authorized roles
      * @custom:oracle Not applicable - no oracle dependency
     */
    function unpause() external onlyRole(EMERGENCY_ROLE) {
        _unpause();
    }



    // =============================================================================
    // UPGRADE AND RECOVERY - Upgrades and recovery
    // =============================================================================



    /**
     * @notice Recovers tokens accidentally sent to the vault to treasury only
     * 
     * @param token Token contract address
     * @param amount Amount to recover
     * 
     * @dev Protections:
     *      - Cannot recover own vault tokens
     *      - Tokens are sent to treasury address only
     *      - Only third-party tokens can be recovered
     * @custom:security Validates input parameters and enforces security checks
     * @custom:validation Validates input parameters and business logic constraints
     * @custom:state-changes Updates contract state variables
     * @custom:events Emits relevant events for state changes
     * @custom:errors Throws custom errors for invalid conditions
     * @custom:reentrancy Not protected by a reentrancy guard
     * @custom:access Restricted to DEFAULT_ADMIN_ROLE
     * @custom:oracle No oracle dependencies
     */
    function recoverToken(
        address token,
        uint256 amount
    ) external onlyRole(DEFAULT_ADMIN_ROLE) {
        // Cap USDC recovery to the excess over tracked collateral, so
        // DEFAULT_ADMIN can never move the vault's USDC backing to treasury (bypassing
        // the 12h upgrade timelock). QEURO is not an accounted vault balance, so stray
        // QEURO remains freely recoverable via the shared library below.
        if (token == address(usdc)) {
            uint256 recoverable = usdc.balanceOf(address(this)) - totalUsdcHeld;
            if (amount > recoverable) revert CommonErrorLibrary.InsufficientBalance();
        }
        // Use the shared library for secure token recovery to treasury
        TreasuryRecoveryLibrary.recoverToken(token, amount, address(this), treasury);
    }

    /**
     * @notice Recover ETH to treasury address only
     * @dev SECURITY: Restricted to treasury to prevent arbitrary ETH transfers
     * 
     * @dev Security considerations:
     *      - Only DEFAULT_ADMIN_ROLE can recover
     *      - Prevents sending to zero address
     *      - Validates balance before attempting transfer
     *      - Uses call() for reliable ETH transfers to any contract
      * @custom:security Validates input parameters and enforces security checks
      * @custom:validation Validates input parameters and business logic constraints
      * @custom:state-changes Updates contract state variables
      * @custom:events Emits relevant events for state changes
      * @custom:errors Throws custom errors for invalid conditions
      * @custom:reentrancy Not protected by a reentrancy guard
      * @custom:access Restricted to authorized roles
      * @custom:oracle Not applicable - no oracle dependency
     */
    // slither-disable-next-line low-level-calls
    function recoverETH() external onlyRole(DEFAULT_ADMIN_ROLE) {
        if (treasury == address(0)) revert CommonErrorLibrary.InvalidAddress();
        uint256 balance = address(this).balance;
        if (balance < 1) revert CommonErrorLibrary.NoETHToRecover();
        (bool success, ) = payable(treasury).call{value: balance}("");
        if (!success) revert CommonErrorLibrary.ETHTransferFailed();
    }

    /**
     * @notice Internal helper to notify HedgerPool about user mints.
     * @dev Mint path must fail if hedger synchronization fails.
     * @param amount Gross USDC amount allocated to hedger fills (6 decimals).
     * @param fillPrice EUR/USD price used for fill accounting (18 decimals).
     * @param qeuroAmount QEURO minted amount to track against hedger exposure (18 decimals).
     * @custom:security Internal hard-fail synchronization helper.
     * @custom:validation No-op on zero amount; otherwise requires downstream HedgerPool success.
     * @custom:state-changes No direct state changes in vault; delegates accounting updates to HedgerPool.
     * @custom:events None in vault.
     * @custom:errors Propagates HedgerPool reverts to preserve atomicity.
     * @custom:reentrancy Not applicable - internal helper.
     * @custom:access Internal helper.
     * @custom:oracle Uses provided cached/fetched fill price from caller context.
     */
    function _syncMintWithHedgersOrRevert(uint256 amount, uint256 fillPrice, uint256 qeuroAmount) internal {
        if (amount == 0) return;
        hedgerPool.recordUserMint(amount, fillPrice, qeuroAmount);
    }

    /**
     * @notice Internal helper to notify HedgerPool about user redeems
     * @dev Releases hedger fills atomically. Reverts propagate, so a paused or
     *      otherwise unavailable HedgerPool blocks the redeem instead of desyncing exposure.
     * @param amount Gross USDC returned to the user (6 decimals)
     * @param redeemPrice EUR/USD oracle price used for the redeem (18 decimals)
     * @param qeuroAmount QEURO amount that was redeemed (18 decimals)
     * @custom:security Internal helper; relies on HedgerPool access control
     * @custom:validation No additional validation beyond non-zero guard
     * @custom:state-changes None inside the vault; delegates to HedgerPool
     * @custom:events None
     * @custom:errors Propagates HedgerPool reverts to preserve redeem/hedger atomicity
     * @custom:reentrancy Not applicable
     * @custom:access Internal helper
     * @custom:oracle Not applicable
     */
    function _syncRedeemWithHedgers(uint256 amount, uint256 redeemPrice, uint256 qeuroAmount) internal {
        if (amount == 0) {
            return;
        }
        // Redeem synchronizes hedger accounting ATOMICALLY, symmetric with
        // `_syncMintWithHedgersOrRevert`. `recordUserRedeem` tolerates "nothing to release"
        // (no active hedger / zero filled volume) by no-op, so a healthy redeem never reverts
        // here; it reverts only when HedgerPool is genuinely unavailable (e.g. paused), which
        // must block the redeem rather than silently desync filled exposure / realized PnL.
        hedgerPool.recordUserRedeem(amount, redeemPrice, qeuroAmount);
    }

    // =============================================================================
    // ADVANCED VIEW FUNCTIONS - Advanced read functions
    // =============================================================================





    /// @notice Variable to store the timestamp of the last valid price update
    uint256 private lastPriceUpdateTime;

    /// @notice Retired annual funding value; preserved exclusively for proxy storage compatibility.
    /// @dev Never read for allocation and never reused as the staking yield haircut.
    uint256 internal fundingRateAnnualBps;

    /// @notice Timestamp of the last yield harvest+distribution per vault id (keeper idempotency).
    /// @dev Set lazily on the first `harvestAndDistributeVaultYield` call for a vault id.
    mapping(uint256 => uint256) internal lastYieldHarvestByVaultId;

    /// @notice Recipient of the staking yield haircut; there is no hedger base allocation.
    /// @dev Falls back to `treasury` when unset (address(0)).
    address internal hedgerYieldRecipient;

    /// @notice Optional volume-dependent execution pricing; appended for proxy storage compatibility.
    /// @dev Zero before coordinated activation. All ordinary mint/redeem routes use this module.
    IExecutionPricing public executionPricing;

    /// @notice Governance share of gross earned staking yield, in bps; zero on upgrade.
    uint256 public hedgerStakingYieldHaircutBps;

    /// @notice Whether the configured module requires atomic signed settlement contexts.
    bool public signedExecutionEnabled;

    /**
     * @notice Dispatch one signed operation with the original caller and existing accounting.
     * @dev Invoked through the consumer; delegatecall retains its storage and original sender.
     * @param callData Complete ABI-encoded operation, including route and output bounds.
     * @param authorization ABI-encoded report or quote authorization required by this entrypoint.
     * @return result ABI-encoded return data of the dispatched operation.
     * @custom:security Consumer permissions and accounting checks remain in force.
     * @custom:validation Applies the selected operation's bounds; failures revert the entire call.
     * @custom:state-changes Updates the calling consumer and downstream contracts as described above.
     * @custom:events Underlying operation and token events when applicable.
     * @custom:errors Reverts on invalid inputs, permissions or failed downstream calls.
     * @custom:reentrancy The consuming operation retains its existing reentrancy guards.
     * @custom:access Consumer entrypoint permissions; this helper grants no additional authority.
     * @custom:oracle Uses the consumer's configured reference and execution paths where the operation requires pricing.
     */
    function executeWithQuote(bytes calldata callData, bytes calldata authorization) external whenNotPaused returns (bytes memory result) {
        _executeSignedExtension();
    }

    /**
     * @notice Begin an atomic pool route bound to its original user and complete calldata.
     * @dev Invoked through the consumer; delegatecall retains its storage and original sender.
     * @param user Original payer whose nonce and settlement are bound.
     * @param callData Complete ABI-encoded operation, including route and output bounds.
     * @param authorization ABI-encoded report or quote authorization required by this entrypoint.
     * @custom:security Consumer permissions and accounting checks remain in force.
     * @custom:validation Applies the selected operation's bounds; failures revert the entire call.
     * @custom:state-changes Updates the calling consumer and downstream contracts as described above.
     * @custom:events Underlying operation and token events when applicable.
     * @custom:errors Reverts on invalid inputs, permissions or failed downstream calls.
     * @custom:reentrancy The consuming operation retains its existing reentrancy guards.
     * @custom:access Consumer entrypoint permissions; this helper grants no additional authority.
     * @custom:oracle Uses the consumer's configured reference and execution paths where the operation requires pricing.
     */
    function preparePoolQuote(address user, bytes calldata callData, bytes calldata authorization) external whenNotPaused {
        _executeSignedExtension();
    }

    /**
     * @notice Finish the atomic pool route after its conversion has been consumed.
     * @dev Invoked through the consumer; delegatecall retains its storage and original sender.
     * @custom:security Consumer permissions and accounting checks remain in force.
     * @custom:validation Applies the selected operation's bounds; failures revert the entire call.
     * @custom:state-changes Updates the calling consumer and downstream contracts as described above.
     * @custom:events Underlying operation and token events when applicable.
     * @custom:errors Reverts on invalid inputs, permissions or failed downstream calls.
     * @custom:reentrancy The consuming operation retains its existing reentrancy guards.
     * @custom:access Consumer entrypoint permissions; this helper grants no additional authority.
     * @custom:oracle Uses the consumer's configured reference and execution paths where the operation requires pricing.
     */
    function finishPoolQuote() external {
        _executeSignedExtension();
    }

    /**
     * @notice Run the governed budgeted emergency redemption path.
     * @dev Invoked through the consumer; delegatecall retains its storage and original sender.
     * @param amount Amount in the token units of the selected operation.
     * @param minimum Minimum acceptable output in the output token's raw units.
     * @custom:security Consumer permissions and accounting checks remain in force.
     * @custom:validation Applies the selected operation's bounds; failures revert the entire call.
     * @custom:state-changes Updates the calling consumer and downstream contracts as described above.
     * @custom:events Underlying operation and token events when applicable.
     * @custom:errors Reverts on invalid inputs, permissions or failed downstream calls.
     * @custom:reentrancy The consuming operation retains its existing reentrancy guards.
     * @custom:access Consumer entrypoint permissions; this helper grants no additional authority.
     * @custom:oracle Uses the consumer's configured reference and execution paths where the operation requires pricing.
     */
    function emergencyRedeemQEURO(uint256 amount, uint256 minimum) external whenNotPaused {
        _executeSignedExtension();
    }

    /// @notice Forward only explicitly declared quote entrypoints to the statically linked extension.
    /// @dev The extension preserves msg.sender, validates mode/access, and delegates only signed selectors.
    function _executeSignedExtension() private {
        address extension = address(SignedSettlementLibrary);
        assembly ("memory-safe") {
            let ptr := mload(0x40)
            calldatacopy(ptr, 0, calldatasize())
            let success := delegatecall(gas(), extension, ptr, calldatasize(), 0, 0)
            returndatacopy(ptr, 0, returndatasize())
            if iszero(success) { revert(ptr, returndatasize()) }
            return(ptr, returndatasize())
        }
    }

    /// @notice Emitted when governance configures the execution pricing module.
    event ExecutionPricingConfigured(address indexed module);

    /**
     * @notice Configure the execution pricing module while settlement is paused.
     * @dev Existing admission must be fully acknowledged before changing modules.
     * @param module Vault-bound module, or zero to deactivate after reconciliation.
     * @custom:security Governance only; cannot discard outstanding admission.
     * @custom:validation Requires paused vault, correct module binding and zero pending exposure.
     * @custom:state-changes Updates executionPricing.
     * @custom:events ExecutionPricingConfigured.
     * @custom:errors Propagates access, pause, binding or pending-exposure errors.
     * @custom:reentrancy Calls trusted read-only module checks.
     * @custom:access GOVERNANCE_ROLE while paused.
     * @custom:oracle No price read.
     */
    function configureExecutionPricing(address module) external onlyRole(GOVERNANCE_ROLE) whenPaused {
        signedExecutionEnabled = ExecutionPricingLibrary.validateConfiguration(executionPricing, module);
        executionPricing = IExecutionPricing(module);
        emit ExecutionPricingConfigured(module);
    }

    /**
     * @notice Toggles dev mode to disable price caching requirements
     * @dev DEV ONLY: When enabled, price deviation checks are skipped for testing
     * @param enabled True to enable dev mode, false to disable
     * @custom:security Only callable by DEFAULT_ADMIN_ROLE
     * @custom:validation No input validation required
     * @custom:state-changes Updates devModeEnabled flag
     * @custom:events Emits DevModeToggled event
     * @custom:errors No errors thrown
     * @custom:reentrancy Not protected - simple state change
     * @custom:access Restricted to DEFAULT_ADMIN_ROLE
     * @custom:oracle No oracle dependencies
     */
    /// @notice Propose a dev-mode change; enforces a 48-hour timelock before it can be applied
    /// @param enabled The desired dev-mode value
    function proposeDevMode(bool enabled) external onlyRole(DEFAULT_ADMIN_ROLE) {
        pendingDevMode = enabled;
        devModePendingAt = block.timestamp + DEV_MODE_DELAY;
        emit DevModeProposed(enabled, devModePendingAt);
    }

    /**
     * @notice Apply a previously proposed dev-mode change after the timelock has elapsed.
     * @dev Finalizes the pending proposal created by `proposeDevMode`.
     * @custom:security Restricted to default admin and time-locked via `DEV_MODE_DELAY`.
     * @custom:validation Requires active pending proposal and elapsed delay.
     * @custom:state-changes Updates `devModeEnabled` and clears `devModePendingAt`.
     * @custom:events Emits `DevModeToggled`.
     * @custom:errors Reverts when no proposal is pending or delay is not satisfied.
     * @custom:reentrancy Not applicable - simple state transition.
     * @custom:access Restricted to `DEFAULT_ADMIN_ROLE`.
     * @custom:oracle No oracle interaction.
     */
    function applyDevMode() external onlyRole(DEFAULT_ADMIN_ROLE) {
        if (devModePendingAt == 0) revert CommonErrorLibrary.InvalidAmount();
        if (block.timestamp < devModePendingAt) revert CommonErrorLibrary.NotActive();
        devModeEnabled = pendingDevMode;
        devModePendingAt = 0;
        emit DevModeToggled(devModeEnabled, msg.sender);
    }
}

// =============================================================================
// END OF QUANTILLONVAULT CONTRACT
// =============================================================================
