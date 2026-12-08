// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {IVersioned} from "../interfaces/IVersioned.sol";

// =============================================================================
// IMPORTS - Chainlink interfaces and OpenZeppelin security
// =============================================================================

// Standard interface for Chainlink price feeds
import {AggregatorV3Interface} from "chainlink-brownie-contracts/contracts/src/v0.8/shared/interfaces/AggregatorV3Interface.sol";

// Quantillon Oracle interface
import {IChainlinkOracle} from "../interfaces/IChainlinkOracle.sol";

// OpenZeppelin role system
import {AccessControlUpgradeable} from "@openzeppelin/contracts-upgradeable/access/AccessControlUpgradeable.sol";

// Emergency pause mechanism
import {PausableUpgradeable} from "@openzeppelin/contracts-upgradeable/utils/PausableUpgradeable.sol";

// Initialization pattern for upgradeable contracts
import {Initializable} from "@openzeppelin/contracts-upgradeable/proxy/utils/Initializable.sol";

// UUPS upgrade pattern
import {UUPSUpgradeable} from "@openzeppelin/contracts-upgradeable/proxy/utils/UUPSUpgradeable.sol";

// ERC20 interface and SafeERC20 for safe transfers
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {Address} from "@openzeppelin/contracts/utils/Address.sol";

// Treasury recovery library for secure ETH recovery
import {TreasuryRecoveryLibrary} from "../libraries/TreasuryRecoveryLibrary.sol";
import {TimeProvider} from "../libraries/TimeProviderLibrary.sol";
import {CommonValidationLibrary} from "../libraries/CommonValidationLibrary.sol";
import {CommonErrorLibrary} from "../libraries/CommonErrorLibrary.sol";

/**
 * @title ChainlinkOracle
 * @notice EUR/USD and USDC/USD price manager for Quantillon Protocol
 * 
 * @dev Key features:
 *      - Fetch EUR/USD price from Chainlink
 *      - Validate USDC/USD (should remain close to $1.00)
 *      - Circuit breakers against outlier prices
 *      - Fallbacks in case of oracle outage
 *      - Data freshness checks
 * 
 * @author Quantillon Protocol - Nicolas Bellengé - @chewbaccoin
 * @custom:security-contact team@quantillon.money
 */
contract ChainlinkOracle is 
    IChainlinkOracle,
    Initializable,
    AccessControlUpgradeable,
    PausableUpgradeable,
    UUPSUpgradeable,
    IVersioned
{

    /**
     * @notice Returns the semantic version of this implementation.
     * @dev Pure getter (no storage slot) read through the proxy, so it reflects the deployed
     *      implementation. Bump per semver on any change; enforced by `make check-version-bump`.
     *      See deployments/{chainId}/versions.json for the deployed impl/commit provenance.
     * @return Semantic version string (e.g. "1.0.0").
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
        return "1.0.5";
    }
    using SafeERC20 for IERC20;
    using Address for address payable;

    // =============================================================================
    // CONSTANTS AND ROLES
    // =============================================================================
    
    /// @notice Role to manage oracle configurations
    bytes32 public constant ORACLE_MANAGER_ROLE = keccak256("ORACLE_MANAGER_ROLE");
    
    /// @notice Role for emergency actions
    bytes32 public constant EMERGENCY_ROLE = keccak256("EMERGENCY_ROLE");
    
    /// @notice Role for contract upgrades
    bytes32 public constant UPGRADER_ROLE = keccak256("UPGRADER_ROLE");

    /// @notice Maximum duration before the EUR/USD price is considered stale (2 hours)
    /// @dev 7200 seconds gives the primary FX feed limited heartbeat headroom while keeping mint/redeem pricing fresh.
    uint256 public constant MAX_PRICE_STALENESS = 2 hours;

    /// @notice Maximum duration before the USDC/USD price is considered stale (25 hours)
    /// @dev Chainlink stablecoin feeds often refresh on a daily heartbeat; this is slightly above that cadence.
    uint256 public constant MAX_USDC_PRICE_STALENESS = 25 hours;
    
    /// @notice Maximum allowed deviation from previous price (5%)
    /// @dev 500 basis points = 5% in basis points (500/10000)
    uint256 public constant MAX_PRICE_DEVIATION = 500;
    
    /// @notice Basis for basis points calculations
    uint256 public constant BASIS_POINTS = 10000;

    /// @notice Maximum timestamp drift tolerance (15 minutes)
    /// @dev Prevents timestamp manipulation attacks by miners
    uint256 public constant MAX_TIMESTAMP_DRIFT = 900;
    
    // BLOCKS_PER_HOUR removed: dead constant, zero consumers.

    // =============================================================================
    // STATE VARIABLES - Contract state variables
    // =============================================================================
    
    /// @notice Interface to Chainlink EUR/USD price feed
    AggregatorV3Interface public eurUsdPriceFeed;
    
    /// @notice Interface to Chainlink USDC/USD price feed
    /// @dev Used for USDC price validation and cross-checking
    /// @dev Should be the official USDC/USD Chainlink feed
    AggregatorV3Interface public usdcUsdPriceFeed;

    /// @notice Optional Chainlink L2 sequencer uptime feed (Base/Arbitrum/etc)
    /// @dev Set to address(0) on L1 (check skipped). On Base set to the Chainlink sequencer feed.
    AggregatorV3Interface public sequencerUptimeFeed;

    /// @notice Grace period after sequencer restart before prices are trusted again
    /// @dev Recommended: 3600 seconds (1 hour) to allow stale data to flush
    uint256 public sequencerGracePeriod;

    /// @notice Treasury address for ETH recovery
    /// @dev SECURITY: Only this address can receive ETH from recoverETH function
    address public treasury;

    /// @notice Minimum accepted EUR/USD price (lower circuit breaker)
    /// @dev Initialized to 0.80 USD per EUR (extreme crisis)
    uint256 public minEurUsdPrice;
    
    /// @notice Maximum accepted EUR/USD price (upper circuit breaker)
    /// @dev Initialized to 1.40 USD per EUR (extreme scenario)
    uint256 public maxEurUsdPrice;
    
    /// @notice Last valid EUR/USD price recorded (18 decimals)
    /// @dev Used as fallback if oracle is down
    uint256 public lastValidEurUsdPrice;
    
    /// @notice Timestamp of the last valid price update
    uint256 public lastPriceUpdateTime;

    /// @notice Block number of the last valid price update
    /// @dev Used for block-based staleness checks to prevent timestamp manipulation
    uint256 public lastPriceUpdateBlock;

    /// @notice Circuit breaker status (true = triggered, fixed prices)
    bool public circuitBreakerTriggered;

    /// @notice USDC/USD tolerance (USDC should remain close to $1.00)
    /// @dev 200 basis points = 2% (USDC can vary between 0.98 and 1.02)
    uint256 public usdcToleranceBps;

    /// @notice Dev mode flag to disable spread deviation checks
    /// @dev When enabled, price deviation checks are skipped (dev/testing only)
    bool public devModeEnabled;

    /// @notice Minimum delay before a proposed dev-mode change takes effect
    uint256 public constant DEV_MODE_DELAY = 48 hours;

    /// @notice Pending dev-mode value awaiting the timelock delay
    bool public pendingDevMode;

    /// @notice Timestamp at which pendingDevMode may be applied (0 = no pending proposal)
    uint256 public devModePendingAt;

    // =============================================================================
    // EVENTS - Events for monitoring and alerts
    // =============================================================================
    
    /// @notice Emitted on each valid price update
    /// @dev OPTIMIZED: Indexed timestamp for efficient time-based filtering
    event PriceUpdated(
        uint256 eurUsdPrice, 
        uint256 usdcUsdPrice, 
        uint256 indexed timestamp
    );
    
    /// @notice Emitted when the circuit breaker is triggered
    /// @dev OPTIMIZED: Indexed reason for efficient filtering by trigger type
    event CircuitBreakerTriggered(
        uint256 attemptedPrice, 
        uint256 lastValidPrice, 
        string indexed reason
    );
    
    /// @notice Emitted when the circuit breaker is reset
    event CircuitBreakerReset(address indexed admin);
    
    /// @notice Emitted when price bounds are modified
    /// @dev OPTIMIZED: Indexed bound type for efficient filtering
    event PriceBoundsUpdated(string indexed boundType, uint256 newMinPrice, uint256 newMaxPrice);
    
    /// @notice Emitted when price feed addresses are updated
    event PriceFeedsUpdated(address newEurUsdFeed, address newUsdcUsdFeed);

    /// @notice Emitted when treasury address is updated
    /// @param newTreasury New treasury address
    event TreasuryUpdated(address indexed newTreasury);

    /// @notice Emitted when ETH is recovered from the contract
    event ETHRecovered(address indexed to, uint256 amount);

    /// @notice Emitted when dev mode is toggled
    /// @param enabled Whether dev mode is enabled or disabled
    /// @param caller Address that triggered the toggle
    event DevModeToggled(bool enabled, address indexed caller);

    /// @notice Emitted when a dev-mode change is proposed
    /// @param pending The proposed dev-mode value
    /// @param activatesAt Timestamp at which the change can be applied
    event DevModeProposed(bool pending, uint256 activatesAt);

    /// @notice Emitted when the sequencer uptime feed is updated
    event SequencerFeedUpdated(address indexed feed, uint256 gracePeriod);

    // =============================================================================
    // INITIALIZER - Initial contract configuration
    // =============================================================================

    /// @notice TimeProvider contract for centralized time management
    /// @dev Used to replace direct block.timestamp usage for testability and consistency
    TimeProvider public immutable TIME_PROVIDER;

    /**
     * @notice Constructor for ChainlinkOracle contract
     * @dev Initializes the TimeProvider and disables initializers for proxy pattern
     * @param _TIME_PROVIDER Address of the TimeProvider contract for centralized time management
     * @custom:security Validates TimeProvider address is not zero
     * @custom:validation Validates _TIME_PROVIDER is not address(0)
     * @custom:state-changes Sets TIME_PROVIDER immutable variable and disables initializers
     * @custom:events No events emitted
     * @custom:errors Throws "Zero address" if _TIME_PROVIDER is address(0)
     * @custom:reentrancy Not applicable - constructor
     * @custom:access Public - anyone can deploy
     * @custom:oracle No oracle dependencies
     */
    /// @custom:oz-upgrades-unsafe-allow constructor
    constructor(TimeProvider _TIME_PROVIDER) {
        if (address(_TIME_PROVIDER) == address(0)) revert("Zero address");
        TIME_PROVIDER = _TIME_PROVIDER;
        _disableInitializers();
    }

    /**
     * @notice Initializes the oracle contract with Chainlink price feeds
     * @dev Sets up all core dependencies, roles, and default configuration parameters
     * @param admin Address with administrator privileges
     * @param _eurUsdPriceFeed Chainlink EUR/USD price feed address on Base
     * @param _usdcUsdPriceFeed Chainlink USDC/USD price feed address on Base
     * @param _treasury Treasury address for ETH recovery
     * @custom:security Validates all addresses are not zero, grants admin roles
     * @custom:validation Validates all input addresses are not address(0)
     * @custom:state-changes Initializes all state variables, sets default price bounds
     * @custom:events Emits PriceUpdated during initial price update
     * @custom:errors Throws "Oracle: Admin cannot be zero" if admin is address(0)
     * @custom:reentrancy Protected by initializer modifier
     * @custom:access Public - only callable once during deployment
     * @custom:oracle Initializes Chainlink price feed interfaces
     */
    function initialize(
        address admin,
        address _eurUsdPriceFeed,
        address _usdcUsdPriceFeed,
        address _treasury
    ) public initializer {
        // Input parameter validation
        CommonValidationLibrary.validateNonZeroAddress(admin, "admin");
        CommonValidationLibrary.validateNonZeroAddress(_eurUsdPriceFeed, "oracle");
        CommonValidationLibrary.validateNonZeroAddress(_usdcUsdPriceFeed, "oracle");
        CommonValidationLibrary.validateNonZeroAddress(_treasury, "treasury");

        // OpenZeppelin module initialization
        __AccessControl_init();
        __Pausable_init();
        __UUPSUpgradeable_init();

        // Role configuration
        _grantRole(DEFAULT_ADMIN_ROLE, admin);
        _grantRole(ORACLE_MANAGER_ROLE, admin);
        _grantRole(EMERGENCY_ROLE, admin);
        _grantRole(UPGRADER_ROLE, admin);

        // Initialize price feed interfaces
        eurUsdPriceFeed = AggregatorV3Interface(_eurUsdPriceFeed);
        usdcUsdPriceFeed = AggregatorV3Interface(_usdcUsdPriceFeed);
        require(_treasury != address(0), "Treasury cannot be zero address");
        CommonValidationLibrary.validateTreasuryAddress(_treasury);
        CommonValidationLibrary.validateNonZeroAddress(_treasury, "treasury");
        treasury = _treasury;

        // Default price bounds configuration
        // EUR/USD historically between 0.80 and 1.40 in extreme cases
        minEurUsdPrice = 0.80e18;  // 0.80 USD per EUR (major crisis)
        maxEurUsdPrice = 1.40e18;  // 1.40 USD per EUR (EUR euphoric run)

        // Tolerance for USDC (should remain close to $1.00)
        usdcToleranceBps = 200;    // 2% tolerance (0.98 - 1.02)

        // Sequencer uptime feed (address(0) on L1 — check skipped)
        sequencerGracePeriod = 3600; // 1 hour grace period after sequencer restart

        // Initialize with current price
        _updatePrices();
    }

    /**
     * @notice Update treasury address
     * @dev SECURITY: Only admin can update treasury address
     * @param _treasury New treasury address
      * @custom:security Validates input parameters and enforces security checks
      * @custom:validation Validates input parameters and business logic constraints
      * @custom:state-changes Updates contract state variables
      * @custom:events Emits relevant events for state changes
      * @custom:errors Throws custom errors for invalid conditions
      * @custom:reentrancy Not protected by a reentrancy guard
      * @custom:access Restricted to authorized roles
      * @custom:oracle Not applicable - no oracle dependency
     */
    function updateTreasury(address _treasury) external onlyRole(DEFAULT_ADMIN_ROLE) {
        require(_treasury != address(0), "Treasury cannot be zero address");
        CommonValidationLibrary.validateNonZeroAddress(_treasury, "treasury");
        treasury = _treasury;
        emit TreasuryUpdated(_treasury);
    }

    /**
     * @notice Removes pause and resumes oracle operations
     * @dev Allows emergency role to unpause the oracle after resolving issues
     * @custom:security Validates emergency role authorization
     * @custom:validation No input validation required
     * @custom:state-changes Removes pause state, resumes oracle operations
     * @custom:events Emits Unpaused event from OpenZeppelin
     * @custom:errors No errors thrown - safe unpause operation
     * @custom:reentrancy Not protected - no external calls
     * @custom:access Restricted to EMERGENCY_ROLE
     * @custom:oracle No oracle dependencies for unpause
     */
    function unpause() external onlyRole(EMERGENCY_ROLE) {
        _unpause();
    }

    // =============================================================================
    // INTERNAL FUNCTIONS - Utility internal functions
    // =============================================================================

    /**
     * @notice Performs division with proper rounding to nearest integer
     * @dev Adds half the divisor before division to achieve proper rounding
     * @param a Numerator
     * @param b Denominator
     * @return Result of division with rounding to nearest
     * @custom:security Validates denominator is not zero to prevent division by zero
     * @custom:validation Validates b > 0
     * @custom:state-changes No state changes - pure function
     * @custom:events No events emitted
     * @custom:errors Throws "Oracle: Division by zero" if b is 0
     * @custom:reentrancy Not applicable - pure function
     * @custom:access Internal function - no access restrictions
     * @custom:oracle No oracle dependencies
     */
    function _divRound(uint256 a, uint256 b) internal pure returns (uint256) {
        CommonValidationLibrary.validatePositiveAmount(b);
        return (a + b / 2) / b;
    }

    /**
     * @notice Validates if a timestamp is recent enough to prevent manipulation attacks
     * @dev Checks timestamp is not in future and not too old beyond staleness + drift limits
     * @param reportedTime The timestamp to validate
     * @return true if the timestamp is valid, false otherwise
     * @custom:security Validates timestamp is not in future and within acceptable age
     * @custom:validation Validates reportedTime <= currentTime and within MAX_PRICE_STALENESS + MAX_TIMESTAMP_DRIFT
     * @custom:state-changes No state changes - view function
     * @custom:events No events emitted
     * @custom:errors No errors thrown - safe view function
     * @custom:reentrancy Not applicable - view function
     * @custom:access Internal function - no access restrictions
     * @custom:oracle No oracle dependencies for timestamp validation
     */
    function _validateTimestamp(uint256 reportedTime) internal view returns (bool) {
        return _validateTimestampWithMaxAge(reportedTime, MAX_PRICE_STALENESS);
    }

    /**
     * @notice Validates a feed timestamp against a caller-selected maximum age.
     * @dev Rejects future-dated timestamps and timestamps older than `maxStaleness + MAX_TIMESTAMP_DRIFT`.
     * @param reportedTime Timestamp reported by the feed.
     * @param maxStaleness Maximum accepted age before drift tolerance.
     * @return true if the timestamp is valid, false otherwise.
     * @custom:security Validates timestamp is not in future and within acceptable age.
     * @custom:validation Validates reportedTime <= currentTime and within maxStaleness + MAX_TIMESTAMP_DRIFT.
     * @custom:state-changes No state changes - view function.
     * @custom:events No events emitted.
     * @custom:errors No errors thrown - safe view function.
     * @custom:reentrancy Not applicable - view function.
     * @custom:access Internal function - no access restrictions.
     * @custom:oracle No oracle dependencies for timestamp validation.
     */
    function _validateTimestampWithMaxAge(uint256 reportedTime, uint256 maxStaleness) internal view returns (bool) {
        // Reject if reported time is in the future
        if (reportedTime > TIME_PROVIDER.currentTime()) return false;
        
        // Check if the timestamp is too old (beyond normal staleness + drift)
        // Use safe arithmetic to prevent underflow
        uint256 maxAllowedAge = maxStaleness + MAX_TIMESTAMP_DRIFT;
        if (TIME_PROVIDER.currentTime() > reportedTime + maxAllowedAge) return false;
        
        return true;
    }

    /**
     * @notice Validates a raw EUR/USD feed value against freshness, bounds, and deviation policy.
     * @dev Checks freshness via _validateTimestamp, scales the raw price, enforces the
     *      [minEurUsdPrice, maxEurUsdPrice] band, and (unless devModeEnabled) rejects a price
     *      deviating more than MAX_PRICE_DEVIATION bps from lastValidEurUsdPrice.
     * @param rawPrice Raw EUR/USD price from the feed.
     * @param updatedAt Feed update timestamp.
     * @param feedDecimals Number of decimals used by the feed.
     * @return price Scaled EUR/USD price, or 0 if validation fails before scaling.
     * @return isValid True when the price can be accepted as the next oracle baseline.
     * @custom:security Enforces staleness, circuit-breaker bounds, and deviation limits before acceptance.
     * @custom:validation Returns isValid=false on stale, non-positive, out-of-bounds, or over-deviation input.
     * @custom:state-changes None - view function.
     * @custom:events None.
     * @custom:errors None - signals failure via the (0, false) return.
     * @custom:reentrancy Not applicable - view function.
     * @custom:access Internal - no access restrictions.
     * @custom:oracle Reads cached bounds/baseline; does not call external feeds.
     */
    function _validateEurUsdPriceData(
        int256 rawPrice,
        uint256 updatedAt,
        uint8 feedDecimals
    ) internal view returns (uint256 price, bool isValid) {
        if (!_validateTimestamp(updatedAt) || rawPrice <= 0) {
            return (0, false);
        }

        price = _scalePrice(rawPrice, feedDecimals);
        isValid = price >= minEurUsdPrice && price <= maxEurUsdPrice;

        if (isValid && lastValidEurUsdPrice > 0 && !devModeEnabled) {
            uint256 base = lastValidEurUsdPrice;
            uint256 diff = price > base ? price - base : base - price;
            uint256 deviationBps = _divRound(diff * BASIS_POINTS, base);
            if (deviationBps > MAX_PRICE_DEVIATION) {
                isValid = false;
            }
        }
    }

    /**
     * @notice Normalizes USDC/USD for PriceUpdated events, falling back to $1.00 if invalid.
     * @dev Returns $1.00 (1e18) unless the feed value is fresh (within MAX_USDC_PRICE_STALENESS),
     *      positive, and within usdcToleranceBps of $1.00, in which case the scaled price is returned.
     * @param rawPrice Raw USDC/USD price from the feed.
     * @param updatedAt Feed update timestamp.
     * @param feedDecimals Number of decimals used by the feed.
     * @return usdcUsdPrice Normalized USDC/USD price (18 decimals); $1.00 on any failure.
     * @custom:security Bounds USDC to a tolerance band so a depegged/stale USDC feed cannot distort events.
     * @custom:validation Falls back to 1e18 on stale, non-positive, or out-of-tolerance input.
     * @custom:state-changes None - view function.
     * @custom:events None.
     * @custom:errors None - falls back to 1e18.
     * @custom:reentrancy Not applicable - view function.
     * @custom:access Internal - no access restrictions.
     * @custom:oracle Used only to enrich PriceUpdated events; does not gate EUR/USD reads.
     */
    function _normalizeUsdcUsdPrice(
        int256 rawPrice,
        uint256 updatedAt,
        uint8 feedDecimals
    ) internal view returns (uint256 usdcUsdPrice) {
        usdcUsdPrice = 1e18;
        if (_validateTimestampWithMaxAge(updatedAt, MAX_USDC_PRICE_STALENESS) && rawPrice > 0) {
            uint256 scaledPrice = _scalePrice(rawPrice, feedDecimals);
            uint256 tolerance = _divRound(1e18 * usdcToleranceBps, BASIS_POINTS);
            uint256 minPrice = 1e18 - tolerance;
            uint256 maxPrice = 1e18 + tolerance;

            if (scaledPrice >= minPrice && scaledPrice <= maxPrice) {
                usdcUsdPrice = scaledPrice;
            }
        }
    }

    /**
     * @notice Reads USDC/USD for update events without making EUR/USD reads depend on USDC health.
     * @dev try/catch reads usdcUsdPriceFeed.latestRoundData()/decimals(); returns $1.00 if the round
     *      is inconsistent or any call reverts, otherwise delegates to _normalizeUsdcUsdPrice. Decoupled
     *      so a failing USDC feed can never block an EUR/USD read.
     * @return usdcUsdPrice USDC/USD price (18 decimals) for event enrichment; $1.00 on any failure.
     * @custom:security Isolates USDC-feed failures from the EUR/USD path via try/catch.
     * @custom:validation Rejects inconsistent rounds (roundId != answeredInRound, startedAt > updatedAt).
     * @custom:state-changes None - view function.
     * @custom:events None.
     * @custom:errors None - all failures fall back to 1e18.
     * @custom:reentrancy Not applicable - view function (external staticcall only).
     * @custom:access Internal - no access restrictions.
     * @custom:oracle Reads the USDC/USD Chainlink feed; result used only for events.
     */
    function _readUsdcUsdPriceForEvent() internal view returns (uint256 usdcUsdPrice) {
        usdcUsdPrice = 1e18;
        try usdcUsdPriceFeed.latestRoundData() returns (
            uint80 roundId,
            int256 rawPrice,
            uint256 startedAt,
            uint256 updatedAt,
            uint80 answeredInRound
        ) {
            if (roundId != answeredInRound || startedAt > updatedAt) {
                return 1e18;
            }

            try usdcUsdPriceFeed.decimals() returns (uint8 feedDecimals) {
                return _normalizeUsdcUsdPrice(rawPrice, updatedAt, feedDecimals);
            } catch {
                return 1e18;
            }
        } catch {
            return 1e18;
        }
    }

    /**
     * @notice Commits an accepted EUR/USD price as the new oracle deviation baseline.
     * @dev Stores the accepted EUR/USD price as the new baseline, records update time/block, and emits
     *      PriceUpdated. Called only after a value passes _validateEurUsdPriceData.
     * @param eurUsdPrice Accepted EUR/USD price to store as the new baseline (18 decimals).
     * @param usdcUsdPrice USDC/USD price included in the emitted event (18 decimals).
     * @custom:security Reached only after validation; advances the deviation baseline used by later reads.
     * @custom:validation Assumes the caller validated the price; performs no checks itself.
     * @custom:state-changes Sets lastValidEurUsdPrice, lastPriceUpdateTime, lastPriceUpdateBlock.
     * @custom:events Emits PriceUpdated(eurUsdPrice, usdcUsdPrice, timestamp).
     * @custom:errors None.
     * @custom:reentrancy Not applicable - no external calls.
     * @custom:access Internal - no access restrictions.
     * @custom:oracle Updates the cached oracle baseline; does not call external feeds.
     */
    function _commitEurUsdPrice(uint256 eurUsdPrice, uint256 usdcUsdPrice) internal {
        lastValidEurUsdPrice = eurUsdPrice;
        lastPriceUpdateTime = TIME_PROVIDER.currentTime();
        lastPriceUpdateBlock = block.number;

        emit PriceUpdated(eurUsdPrice, usdcUsdPrice, TIME_PROVIDER.currentTime());
    }

    /**
     * @notice Updates and validates internal prices
     * @dev Internal function called during initialization and resets, fetches fresh prices from Chainlink
     * @custom:security Validates price data integrity, circuit breaker bounds, and deviation limits
     * @custom:validation Validates roundId == answeredInRound, startedAt <= updatedAt, price > 0
     * @custom:state-changes Updates lastValidEurUsdPrice, lastPriceUpdateTime, lastPriceUpdateBlock
     * @custom:events Emits PriceUpdated with current prices or CircuitBreakerTriggered if invalid
     * @custom:errors Throws "EUR/USD price data is stale" if roundId != answeredInRound
     * @custom:reentrancy Not protected - internal function only
     * @custom:access Internal function - no access restrictions
     * @custom:oracle Fetches fresh prices from Chainlink EUR/USD and USDC/USD feeds
     */
    function _updatePrices() internal {
        // Fetch EUR/USD price data directly from Chainlink
        (uint80 eurUsdRoundId, int256 eurUsdRawPrice, uint256 eurUsdStartedAt, uint256 eurUsdUpdatedAt, uint80 eurUsdAnsweredInRound) = eurUsdPriceFeed.latestRoundData();
        
        // Validate data integrity - ensure roundId matches answeredInRound and data is not too old
        CommonValidationLibrary.validateCondition(eurUsdRoundId == eurUsdAnsweredInRound, "oracle");
        CommonValidationLibrary.validateCondition(eurUsdStartedAt <= eurUsdUpdatedAt, "oracle");
        
        // Fetch USDC/USD price data directly from Chainlink
        (uint80 usdcUsdRoundId, int256 usdcUsdRawPrice, uint256 usdcUsdStartedAt, uint256 usdcUsdUpdatedAt, uint80 usdcUsdAnsweredInRound) = usdcUsdPriceFeed.latestRoundData();
        
        // Validate data integrity - ensure roundId matches answeredInRound and data is not too old
        CommonValidationLibrary.validateCondition(usdcUsdRoundId == usdcUsdAnsweredInRound, "oracle");
        CommonValidationLibrary.validateCondition(usdcUsdStartedAt <= usdcUsdUpdatedAt, "oracle");
        
        uint8 eurUsdFeedDecimals = eurUsdPriceFeed.decimals();
        (uint256 eurUsdPrice, bool eurUsdValid) =
            _validateEurUsdPriceData(eurUsdRawPrice, eurUsdUpdatedAt, eurUsdFeedDecimals);
        
        // If EUR/USD invalid, trigger the circuit breaker
        if (!eurUsdValid) {
            circuitBreakerTriggered = true;
            emit CircuitBreakerTriggered(
                eurUsdPrice, 
                lastValidEurUsdPrice, 
                "Price validation failed during update"
            );
            return;
        }
        
        uint8 usdcUsdFeedDecimals = usdcUsdPriceFeed.decimals();
        uint256 usdcUsdPrice = _normalizeUsdcUsdPrice(usdcUsdRawPrice, usdcUsdUpdatedAt, usdcUsdFeedDecimals);
        _commitEurUsdPrice(eurUsdPrice, usdcUsdPrice);
    }

    /**
     * @notice Scale price to 18 decimals for consistency
     * @dev Converts Chainlink price from its native decimals to 18 decimals with proper rounding
     * @param rawPrice Raw price from Chainlink
     * @param decimals Number of decimals in raw price
     * @return Scaled price with 18 decimals
     * @custom:security Validates rawPrice > 0 and handles decimal conversion safely
     * @custom:validation Validates rawPrice > 0, returns 0 if invalid
     * @custom:state-changes No state changes - pure function
     * @custom:events No events emitted
     * @custom:errors No errors thrown - safe arithmetic used
     * @custom:reentrancy Not applicable - pure function
     * @custom:access Internal function - no access restrictions
     * @custom:oracle No oracle dependencies for price scaling
     */
    function _scalePrice(int256 rawPrice, uint8 decimals) internal pure returns (uint256) {
        if (rawPrice <= 0) return 0;

        // forge-lint: disable-next-line(unsafe-typecast)
        uint256 price = uint256(rawPrice);
        
        if (decimals == 18) {
            return price;
        } else if (decimals < 18) {
            // Multiply by 10^(18-decimals) to scale up
            return price * (10 ** (18 - decimals));
        } else {
            // Divide by 10^(decimals-18) to scale down with rounding
            uint256 divisor = 10 ** (decimals - 18);
            uint256 halfDivisor = divisor / 2;
            return (price + halfDivisor) / divisor; // Round to nearest
        }
    }

    // =============================================================================
    // VIEW FUNCTIONS - Read functions for monitoring
    // =============================================================================

    /**
     * @notice Retrieves the oracle global health status
     * @dev Checks freshness of both price feeds and overall system health
     * @return isHealthy true if everything operates normally
     * @return eurUsdFresh true if EUR/USD price is fresh
     * @return usdcUsdFresh true if USDC/USD price is fresh
     * @custom:security Validates price feed connectivity and data integrity
     * @custom:validation No input validation required - view function
     * @custom:state-changes No state changes - view function only
     * @custom:events No events emitted
     * @custom:errors No errors thrown - safe view function with try/catch
     * @custom:reentrancy Not applicable - view function
     * @custom:access Public - anyone can check oracle health
     * @custom:oracle Checks connectivity to Chainlink EUR/USD and USDC/USD feeds
     */
    function getOracleHealth() 
        external 
        view 
        returns (
            bool isHealthy,
            bool eurUsdFresh,
            bool usdcUsdFresh
        ) 
    {
        // Check EUR/USD price freshness directly
        try eurUsdPriceFeed.latestRoundData() returns (
            uint80 roundId,
            int256 price,
            uint256 startedAt,
            uint256 updatedAt,
            uint80 answeredInRound
        ) {
            // Use all return values meaningfully
            eurUsdFresh = _validateTimestamp(updatedAt) && (roundId == answeredInRound) && (price > 0) && (startedAt <= updatedAt);
        } catch {
            eurUsdFresh = false;
        }
        
        // Check USDC/USD price freshness directly
        try usdcUsdPriceFeed.latestRoundData() returns (
            uint80 roundId,
            int256 price,
            uint256 startedAt,
            uint256 updatedAt,
            uint80 answeredInRound
        ) {
            // Use all return values meaningfully
            usdcUsdFresh = _validateTimestampWithMaxAge(updatedAt, MAX_USDC_PRICE_STALENESS) && (roundId == answeredInRound) && (price > 0) && (startedAt <= updatedAt);
        } catch {
            usdcUsdFresh = false;
        }
        
        // Oracle is healthy if:
        // - Both prices are fresh
        // - The circuit breaker is not triggered
        // - The contract is not paused
        isHealthy = eurUsdFresh && 
                   usdcUsdFresh && 
                   !circuitBreakerTriggered && 
                   !paused();
    }

    /**
     * @notice Retrieves detailed information about the EUR/USD price
     * @dev Provides comprehensive EUR/USD price data including staleness and bounds checks
     * @return currentPrice Current price (may be fallback)
     * @return lastValidPrice Last validated price
     * @return lastUpdate Timestamp reported by the underlying EUR/USD feed
     * @return isStale true if the price is stale
     * @return withinBounds true if within acceptable bounds
     * @custom:security Validates price feed data integrity and circuit breaker status
     * @custom:validation No input validation required - view function
     * @custom:state-changes No state changes - view function only
     * @custom:events No events emitted
     * @custom:errors No errors thrown - safe view function with try/catch
     * @custom:reentrancy Not applicable - view function
     * @custom:access Public - anyone can query EUR/USD details
     * @custom:oracle Fetches fresh data from Chainlink EUR/USD price feed
     */
    function getEurUsdDetails() 
        external 
        view 
        returns (
            uint256 currentPrice,
            uint256 lastValidPrice,
            uint256 lastUpdate,
            bool isStale,
            bool withinBounds
        ) 
    {
        try eurUsdPriceFeed.latestRoundData() returns (
            uint80 roundId,
            int256 rawPrice,
            uint256 startedAt,
            uint256 updatedAt,
            uint80 answeredInRound
        ) {
            lastUpdate = updatedAt;
            isStale = !_validateTimestamp(updatedAt) || (roundId != answeredInRound) || (rawPrice <= 0) || (startedAt > updatedAt);

            if (circuitBreakerTriggered || paused() || isStale) {
                currentPrice = lastValidEurUsdPrice;
            } else {
                uint8 feedDecimals = eurUsdPriceFeed.decimals();
                currentPrice = _scalePrice(rawPrice, feedDecimals);

                // Check bounds and deviation
                bool isValid = currentPrice >= minEurUsdPrice && currentPrice <= maxEurUsdPrice;

                // Skip deviation check if dev mode is enabled
                if (isValid && lastValidEurUsdPrice > 0 && !devModeEnabled) {
                    uint256 base = lastValidEurUsdPrice;
                    uint256 diff = currentPrice > base ? currentPrice - base : base - currentPrice;
                    uint256 deviationBps = _divRound(diff * BASIS_POINTS, base);
                    if (deviationBps > MAX_PRICE_DEVIATION) {
                        isValid = false;
                    }
                }

                if (!isValid) {
                    currentPrice = lastValidEurUsdPrice;
                }
            }
        } catch {
            lastUpdate = 0;
            isStale = true;
            currentPrice = lastValidEurUsdPrice;
        }

        lastValidPrice = lastValidEurUsdPrice;
        
        // Bounds check
        withinBounds = currentPrice >= minEurUsdPrice && currentPrice <= maxEurUsdPrice;
    }

    /**
     * @notice Reads an independent EUR/USD reference without using the cached baseline.
     * @dev Used by market-price validation and degraded redemption. The result is view-only and
     * applies feed integrity, sequencer, freshness, positivity, and absolute-bound checks.
     * @return price Fresh normalized EUR/USD price, or zero when invalid.
     * @return updatedAt Feed timestamp.
     * @return isValid Whether the reference is independently valid.
     * @custom:security Does not substitute cached prices or bypass sequencer checks.
     * @custom:validation Rejects stale, future, malformed, nonpositive, and out-of-range data.
     * @custom:state-changes None.
     * @custom:events None.
     * @custom:errors Returns false on feed failure.
     * @custom:reentrancy Read-only feed calls.
     * @custom:access Public.
     * @custom:oracle Reads the configured Chainlink EUR/USD and sequencer feeds.
     */
    function peekEurUsdPrice() external view returns (uint256 price, uint256 updatedAt, bool isValid) {
        try eurUsdPriceFeed.latestRoundData() returns (
            uint80 roundId,
            int256 rawPrice,
            uint256 startedAt,
            uint256 feedUpdatedAt,
            uint80 answeredInRound
        ) {
            updatedAt = feedUpdatedAt;
            if (address(sequencerUptimeFeed) != address(0)) {
                try sequencerUptimeFeed.latestRoundData() returns (
                    uint80 seqRoundId,
                    int256 seqAnswer,
                    uint256 seqStartedAt,
                    uint256 seqUpdatedAt,
                    uint80 seqAnsweredInRound
                ) {
                    uint256 nowT = TIME_PROVIDER.currentTime();
                    if (seqRoundId == 0 || seqAnsweredInRound < seqRoundId || seqUpdatedAt < seqStartedAt ||
                        seqAnswer != 0 || nowT < seqStartedAt || nowT - seqStartedAt < sequencerGracePeriod) {
                        return (0, updatedAt, false);
                    }
                } catch {
                    return (0, updatedAt, false);
                }
            }
            if (roundId != answeredInRound || startedAt > feedUpdatedAt || rawPrice <= 0 || !_validateTimestamp(feedUpdatedAt)) {
                return (0, updatedAt, false);
            }
            uint8 feedDecimals = eurUsdPriceFeed.decimals();
            price = _scalePrice(rawPrice, feedDecimals);
            isValid = price >= minEurUsdPrice && price <= maxEurUsdPrice;
        } catch {
            return (0, 0, false);
        }
    }

    /**
     * @notice Retrieves current configuration parameters
     * @dev Returns all key configuration values for oracle operations
     * @return minPrice Minimum EUR/USD price
     * @return maxPrice Maximum EUR/USD price
     * @return maxStaleness Maximum duration before staleness
     * @return usdcTolerance USDC tolerance in basis points
     * @return circuitBreakerActive Circuit breaker status
     * @custom:security No security validations required - view function
     * @custom:validation No input validation required - view function
     * @custom:state-changes No state changes - view function only
     * @custom:events No events emitted
     * @custom:errors No errors thrown - safe view function
     * @custom:reentrancy Not applicable - view function
     * @custom:access Public - anyone can query configuration
     * @custom:oracle No oracle dependencies for configuration query
     */
    function getOracleConfig() 
        external 
        view 
        returns (
            uint256 minPrice,
            uint256 maxPrice,
            uint256 maxStaleness,
            uint256 usdcTolerance,
            bool circuitBreakerActive
        ) 
    {
        return (
            minEurUsdPrice,
            maxEurUsdPrice,
            MAX_PRICE_STALENESS,
            usdcToleranceBps,
            circuitBreakerTriggered
        );
    }

    /**
     * @notice Retrieves addresses of the Chainlink price feeds used
     * @dev Returns feed addresses and their decimal configurations
     * @return eurUsdFeedAddress EUR/USD feed address
     * @return usdcUsdFeedAddress USDC/USD feed address
     * @return eurUsdDecimals Number of decimals for the EUR/USD feed
     * @return usdcUsdDecimals Number of decimals for the USDC/USD feed
     * @custom:security No security validations required - view function
     * @custom:validation No input validation required - view function
     * @custom:state-changes No state changes - view function only
     * @custom:events No events emitted
     * @custom:errors No errors thrown - safe view function
     * @custom:reentrancy Not applicable - view function
     * @custom:access Public - anyone can query feed addresses
     * @custom:oracle Queries decimal configuration from Chainlink feeds
     */
    function getPriceFeedAddresses() 
        external 
        view 
        returns (
            address eurUsdFeedAddress,
            address usdcUsdFeedAddress,
            uint8 eurUsdDecimals,
            uint8 usdcUsdDecimals
        ) 
    {
        return (
            address(eurUsdPriceFeed),
            address(usdcUsdPriceFeed),
            eurUsdPriceFeed.decimals(),
            usdcUsdPriceFeed.decimals()
        );
    }

    /**
     * @notice Tests connectivity to the Chainlink price feeds
     * @dev Tests if both price feeds are responding and returns latest round information
     * @return eurUsdConnected true if the EUR/USD feed responds
     * @return usdcUsdConnected true if the USDC/USD feed responds
     * @return eurUsdLatestRound Latest round ID for EUR/USD
     * @return usdcUsdLatestRound Latest round ID for USDC/USD
     * @custom:security Validates price feed connectivity and data integrity
     * @custom:validation No input validation required - view function
     * @custom:state-changes No state changes - view function only
     * @custom:events No events emitted
     * @custom:errors No errors thrown - safe view function with try/catch
     * @custom:reentrancy Not applicable - view function
     * @custom:access Public - anyone can test feed connectivity
     * @custom:oracle Tests connectivity to Chainlink EUR/USD and USDC/USD feeds
     */
    function checkPriceFeedConnectivity() 
        external 
        view 
        returns (
            bool eurUsdConnected,
            bool usdcUsdConnected,
            uint80 eurUsdLatestRound,
            uint80 usdcUsdLatestRound
        ) 
    {
        // Test EUR/USD feed
        try eurUsdPriceFeed.latestRoundData() returns (
            uint80 roundId,
            int256 price,
            uint256 startedAt,
            uint256 updatedAt,
            uint80 answeredInRound
        ) {
            // Use all return values meaningfully
            eurUsdConnected = (price > 0) && (roundId == answeredInRound) && (startedAt <= updatedAt);
            eurUsdLatestRound = roundId;
        } catch {
            eurUsdConnected = false;
            eurUsdLatestRound = 0;
        }

        // Test USDC/USD feed
        try usdcUsdPriceFeed.latestRoundData() returns (
            uint80 roundId,
            int256 price,
            uint256 startedAt,
            uint256 updatedAt,
            uint80 answeredInRound
        ) {
            // Use all return values meaningfully
            usdcUsdConnected = (price > 0) && (roundId == answeredInRound) && (startedAt <= updatedAt);
            usdcUsdLatestRound = roundId;
        } catch {
            usdcUsdConnected = false;
            usdcUsdLatestRound = 0;
        }
    }

    // =============================================================================
    // UPGRADE FUNCTION - Upgrade authorization
    // =============================================================================

    /**
     * @notice Authorizes oracle contract upgrades
     * @param newImplementation Address of the new implementation
     */
    function _authorizeUpgrade(address newImplementation) 
        internal 
        override 
        onlyRole(UPGRADER_ROLE) 
    {
        // Additional validations can be added here
        // For example: verify newImplementation compatibility
    }

    // =============================================================================
    // EMERGENCY RECOVERY - Emergency recovery functions
    // =============================================================================

    /**
     * @notice Recovers tokens accidentally sent to the contract to treasury only
     * @dev Emergency function to recover ERC20 tokens that are not part of normal operations
     * @param token Address of the token to recover
     * @param amount Amount to recover
     * @custom:security Validates admin role and uses secure recovery library
     * @custom:validation No input validation required - library handles validation
     * @custom:state-changes Transfers tokens from contract to treasury
     * @custom:events No events emitted - library handles events
     * @custom:errors No errors thrown - library handles error cases
     * @custom:reentrancy Not protected - library handles reentrancy
     * @custom:access Restricted to DEFAULT_ADMIN_ROLE
     * @custom:oracle No oracle dependencies for token recovery
     */
    function recoverToken(
        address token,
        uint256 amount
    ) external onlyRole(DEFAULT_ADMIN_ROLE) {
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
    function recoverETH() external onlyRole(DEFAULT_ADMIN_ROLE) {
        if (treasury == address(0)) revert CommonErrorLibrary.InvalidAddress();
        uint256 balance = address(this).balance;
        if (balance < 1) revert CommonErrorLibrary.NoETHToRecover();
        emit ETHRecovered(treasury, balance);
        payable(treasury).sendValue(balance);
    }

    // =============================================================================
    // EMERGENCY FUNCTIONS - Emergency controls
    // =============================================================================

    /**
     * @notice Resets the circuit breaker and resumes oracle usage
     * 
     * @dev Emergency action after resolving an incident.
     *      Restarts price updates and disables fallback mode.
      * @custom:security Validates input parameters and enforces security checks
      * @custom:validation Validates input parameters and business logic constraints
      * @custom:state-changes Updates contract state variables
      * @custom:events Emits relevant events for state changes
      * @custom:errors Throws custom errors for invalid conditions
      * @custom:reentrancy Not protected by a reentrancy guard
      * @custom:access Restricted to authorized roles
      * @custom:oracle Requires fresh oracle price data
     */
    function resetCircuitBreaker() external onlyRole(EMERGENCY_ROLE) {
        circuitBreakerTriggered = false;
        _updatePrices(); // Attempt immediate update
        emit CircuitBreakerReset(msg.sender);
    }

    /**
     * @notice Manually triggers the circuit breaker
     * 
     * @dev Used when the team detects an issue with the oracles.
     *      Forces the use of the last known valid price.
      * @custom:security Validates input parameters and enforces security checks
      * @custom:validation Validates input parameters and business logic constraints
      * @custom:state-changes Updates contract state variables
      * @custom:events Emits relevant events for state changes
      * @custom:errors Throws custom errors for invalid conditions
      * @custom:reentrancy Not protected by a reentrancy guard
      * @custom:access Restricted to authorized roles
      * @custom:oracle Not applicable - no oracle dependency
     */
    function triggerCircuitBreaker() external onlyRole(EMERGENCY_ROLE) {
        circuitBreakerTriggered = true;
    }

    /**
     * @notice Pauses all oracle operations
     * @dev Emergency function to pause oracle in case of critical issues
     * @custom:security Validates emergency role authorization
     * @custom:validation No input validation required
     * @custom:state-changes Sets pause state, stops oracle operations
     * @custom:events Emits Paused event from OpenZeppelin
     * @custom:errors No errors thrown - safe pause operation
     * @custom:reentrancy Not protected - no external calls
     * @custom:access Restricted to EMERGENCY_ROLE
     * @custom:oracle No oracle dependencies for pause
     */
    function pause() external onlyRole(EMERGENCY_ROLE) {
        _pause();
    }

    /**
     * @notice Retrieves the current EUR/USD price with full validation
     * 
     * @return price EUR/USD price in 18 decimals (e.g., 1.10e18 = 1.10 USD per EUR)
     * @return isValid true if the price is fresh and within acceptable bounds
     * 
     * @dev Validation process:
     *      1. Check circuit breaker status
     *      2. Fetch from Chainlink
     *      3. Freshness check (< 1 hour)
     *      4. Convert to 18 decimals
     *      5. Check min/max bounds
     *      6. Return valid price or fallback
     * 
     * @custom:security Validates timestamp freshness, circuit breaker status, price bounds
     * @custom:validation Checks price > 0, timestamp < 1 hour old, within min/max bounds
     * @custom:state-changes Updates lastValidEurUsdPrice, lastPriceUpdateTime, and lastPriceUpdateBlock when valid
     * @custom:events Emits PriceUpdated when a valid price advances the baseline
     * @custom:errors No errors thrown - returns fallback price if invalid
     * @custom:reentrancy Not protected - external oracle reads only
     * @custom:access Public - no access restrictions
     * @custom:oracle Requires fresh Chainlink EUR/USD price feed data
     */
    function getEurUsdPrice() external returns (uint256 price, bool isValid) {
        // If circuit breaker is active or contract is paused, use the last valid price
        if (circuitBreakerTriggered || paused()) {
            return (lastValidEurUsdPrice, false);
        }

        // L2 sequencer uptime check (skipped on L1 when feed is address(0))
        if (address(sequencerUptimeFeed) != address(0)) {
            (
                uint80 seqRoundId,
                int256 seqAnswer,
                uint256 seqStartedAt,
                uint256 seqUpdatedAt,
                uint80 seqAnsweredInRound
            ) = sequencerUptimeFeed.latestRoundData();
            if (seqRoundId == 0 || seqAnsweredInRound < seqRoundId || seqUpdatedAt < seqStartedAt) {
                return (lastValidEurUsdPrice, false);
            }
            // seqAnswer == 0 means sequencer is up; non-zero means down.
            // Guard a future-dated seqStartedAt so the subtraction can't
            // underflow-revert a fail-safe read (a malfunctioning feed => treat as unsafe).
            uint256 nowT = TIME_PROVIDER.currentTime();
            if (seqAnswer != 0 || nowT < seqStartedAt || nowT - seqStartedAt < sequencerGracePeriod) {
                return (lastValidEurUsdPrice, false);
            }
        }

        // Fetch data from Chainlink
        (uint80 roundId, int256 rawPrice, uint256 startedAt, uint256 updatedAt, uint80 answeredInRound) = eurUsdPriceFeed.latestRoundData();
        
        // Data freshness check with timestamp validation and data integrity
        if (!_validateTimestamp(updatedAt) || rawPrice <= 0 || roundId != answeredInRound || startedAt > updatedAt) {
            return (lastValidEurUsdPrice, false);
        }

        uint8 feedDecimals = eurUsdPriceFeed.decimals();
        (price, isValid) = _validateEurUsdPriceData(rawPrice, updatedAt, feedDecimals);
        
        // If price invalid, return the last valid price
        if (!isValid) {
            price = lastValidEurUsdPrice;
            return (price, false);
        }

        _commitEurUsdPrice(price, _readUsdcUsdPriceForEvent());
    }

    /**
     * @notice Retrieves the USDC/USD price with validation
     * 
     * @return price USDC/USD price in 18 decimals (should be close to 1.0e18)
     * @return isValid true if USDC remains close to $1.00
     * 
     * @dev USDC is expected to maintain parity with USD.
     *      A large deviation indicates a systemic issue.
     * 
     * @custom:security Validates timestamp freshness, USDC tolerance bounds
     * @custom:validation Checks price > 0, timestamp < 1 hour old, within USDC tolerance
     * @custom:state-changes No state changes - view function only
     * @custom:events No events emitted
     * @custom:errors No errors thrown - returns $1.00 fallback if invalid
     * @custom:reentrancy Not applicable - view function
     * @custom:access Public - no access restrictions
     * @custom:oracle Requires fresh Chainlink USDC/USD price feed data
     */
    function getUsdcUsdPrice() external view returns (uint256 price, bool isValid) {
        // Fetch from Chainlink
        (uint80 roundId, int256 rawPrice, uint256 startedAt, uint256 updatedAt, uint80 answeredInRound) = usdcUsdPriceFeed.latestRoundData();
        
        // Freshness check with timestamp validation and data integrity
        if (!_validateTimestampWithMaxAge(updatedAt, MAX_USDC_PRICE_STALENESS) || rawPrice <= 0 || roundId != answeredInRound || startedAt > updatedAt) {
            return (1e18, false); // Fallback to $1.00
        }

        // Convert to 18 decimals
        uint8 feedDecimals = usdcUsdPriceFeed.decimals();
        price = _scalePrice(rawPrice, feedDecimals);

        // USDC must stay within tolerance around $1.00

        uint256 tolerance = _divRound(1e18 * usdcToleranceBps, BASIS_POINTS);
        uint256 minPrice = 1e18 - tolerance;  // e.g., 0.98e18
        uint256 maxPrice = 1e18 + tolerance;  // e.g., 1.02e18
        
        isValid = price >= minPrice && price <= maxPrice;
        
        // If USDC exceeds tolerance, use $1.00 by default
        if (!isValid) {
            price = 1e18;
        }
    }

    // =============================================================================
    // ADMIN FUNCTIONS - Administrative functions
    // =============================================================================

    /**
     * @notice Updates price bounds for the circuit breaker
     * @dev Allows oracle manager to adjust price thresholds based on market conditions
     * @param _minPrice Minimum accepted EUR/USD price (18 decimals)
     * @param _maxPrice Maximum accepted EUR/USD price (18 decimals)
     * @custom:security Validates oracle manager role and price bounds constraints
     * @custom:validation Validates _minPrice > 0, _maxPrice > _minPrice, _maxPrice < 10e18
     * @custom:state-changes Updates minEurUsdPrice and maxEurUsdPrice
     * @custom:events Emits PriceBoundsUpdated with new bounds
     * @custom:errors Throws "Oracle: Min price must be positive" if _minPrice <= 0
     * @custom:reentrancy Not protected - no external calls
     * @custom:access Restricted to ORACLE_MANAGER_ROLE
     * @custom:oracle No oracle dependencies for bounds update
     */
    function updatePriceBounds(
        uint256 _minPrice,
        uint256 _maxPrice
    ) external onlyRole(ORACLE_MANAGER_ROLE) {
        CommonValidationLibrary.validatePositiveAmount(_minPrice);
        CommonValidationLibrary.validateCondition(_maxPrice > _minPrice, "price");
        CommonValidationLibrary.validateMaxAmount(_maxPrice, 10e18); // Sanity check

        minEurUsdPrice = _minPrice;
        maxEurUsdPrice = _maxPrice;

        emit PriceBoundsUpdated("bounds", _minPrice, _maxPrice);
    }

    /**
     * @notice Updates the tolerance for USDC/USD
     * @dev Allows oracle manager to adjust USDC price tolerance around $1.00
     * @param newToleranceBps New tolerance in basis points (e.g., 200 = 2%)
     * @custom:security Validates oracle manager role and tolerance constraints
     * @custom:validation Validates newToleranceBps <= 1000 (max 10%)
     * @custom:state-changes Updates usdcToleranceBps
     * @custom:events No events emitted for tolerance update
     * @custom:errors Throws "Oracle: Tolerance too high" if newToleranceBps > 1000
     * @custom:reentrancy Not protected - no external calls
     * @custom:access Restricted to ORACLE_MANAGER_ROLE
     * @custom:oracle No oracle dependencies for tolerance update
     */
    function updateUsdcTolerance(uint256 newToleranceBps) 
        external 
        onlyRole(ORACLE_MANAGER_ROLE) 
    {
        CommonValidationLibrary.validatePercentage(newToleranceBps, 1000); // Max 10%
        usdcToleranceBps = newToleranceBps;
    }

    /**
     * @notice Updates the Chainlink price feed addresses
     * @dev Allows oracle manager to update price feed addresses for maintenance or upgrades
     * @param _eurUsdFeed New EUR/USD feed address
     * @param _usdcUsdFeed New USDC/USD feed address
     * @custom:security Validates oracle manager role and feed address constraints
     * @custom:validation Validates both feed addresses are not address(0)
     * @custom:state-changes Updates eurUsdPriceFeed and usdcUsdPriceFeed interfaces
     * @custom:events Emits PriceFeedsUpdated with new feed addresses
     * @custom:errors Throws "Oracle: EUR/USD feed cannot be zero" if _eurUsdFeed is address(0)
     * @custom:reentrancy Not protected - no external calls
     * @custom:access Restricted to ORACLE_MANAGER_ROLE
     * @custom:oracle Updates Chainlink price feed interface addresses
     */
    function updatePriceFeeds(
        address _eurUsdFeed,
        address _usdcUsdFeed
    ) external onlyRole(ORACLE_MANAGER_ROLE) {
        CommonValidationLibrary.validateNonZeroAddress(_eurUsdFeed, "oracle");
        CommonValidationLibrary.validateNonZeroAddress(_usdcUsdFeed, "oracle");

        eurUsdPriceFeed = AggregatorV3Interface(_eurUsdFeed);
        usdcUsdPriceFeed = AggregatorV3Interface(_usdcUsdFeed);

        emit PriceFeedsUpdated(_eurUsdFeed, _usdcUsdFeed);
    }

    /**
     * @notice Toggles dev mode to disable spread deviation checks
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
    /**
     * @notice Propose a dev-mode change; enforces a 48-hour timelock before it can be applied.
     * @dev Stores the desired `devModeEnabled` value in `pendingDevMode` and sets
     *      `devModePendingAt` to `block.timestamp + DEV_MODE_DELAY`. No immediate effect
     *      on live price checks until `applyDevMode` is called after the delay.
     * @param enabled The desired dev-mode value to be applied after the delay.
     * @custom:security Only callable by `DEFAULT_ADMIN_ROLE`; separates intent (propose)
     *                  from effect (apply) to protect against rushed changes.
     * @custom:validation Accepts both `true` and `false`; uses a fixed delay for all changes.
     * @custom:state-changes Updates `pendingDevMode` and `devModePendingAt`.
     * @custom:events Emits `DevModeProposed(enabled, devModePendingAt)`.
     * @custom:errors None – proposal is always recorded.
     * @custom:reentrancy Not applicable – no external calls after state updates.
     * @custom:access Restricted to `DEFAULT_ADMIN_ROLE`.
     * @custom:oracle No direct oracle dependency; controls deviation checks in price paths.
     */
    function proposeDevMode(bool enabled) external onlyRole(DEFAULT_ADMIN_ROLE) {
        pendingDevMode = enabled;
        devModePendingAt = TIME_PROVIDER.currentTime() + DEV_MODE_DELAY;
        emit DevModeProposed(enabled, devModePendingAt);
    }

    /**
     * @notice Apply a previously proposed dev-mode change after the timelock has elapsed.
     * @dev Reads `pendingDevMode` and sets `devModeEnabled` once `block.timestamp`
     *      is greater than or equal to `devModePendingAt`. Resets `devModePendingAt`
     *      back to 0 to clear the proposal.
     * @custom:security Only callable by `DEFAULT_ADMIN_ROLE`; enforces a mandatory delay
     *                  between proposal and activation of dev mode.
     * @custom:validation Reverts if there is no pending proposal or the delay has not yet elapsed.
     * @custom:state-changes Updates `devModeEnabled` and clears `devModePendingAt`.
     * @custom:events Emits `DevModeToggled(devModeEnabled, msg.sender)`.
     * @custom:errors InvalidAmount if no pending proposal; NotActive if delay window not yet reached.
     * @custom:reentrancy Not applicable – no external calls after state updates.
     * @custom:access Restricted to `DEFAULT_ADMIN_ROLE`.
     * @custom:oracle No direct oracle dependency; influences later deviation checks.
     */
    function applyDevMode() external onlyRole(DEFAULT_ADMIN_ROLE) {
        if (devModePendingAt == 0) revert CommonErrorLibrary.InvalidAmount();
        if (TIME_PROVIDER.currentTime() < devModePendingAt) revert CommonErrorLibrary.NotActive();
        devModeEnabled = pendingDevMode;
        devModePendingAt = 0;
        emit DevModeToggled(devModeEnabled, msg.sender);
    }

    /**
     * @notice Configure the L2 sequencer uptime feed for Base/Arbitrum deployments
     * @dev Set `feed` to address(0) on L1 to skip the sequencer check.
     *      On Base mainnet use: 0xBCF85224fc0756B9Fa45aA7892530B47e10b6433
     * @param feed Chainlink sequencer uptime feed address (address(0) to disable)
     * @param gracePeriod Seconds to wait after sequencer restart before trusting prices again
     * @custom:security Restricted to ORACLE_MANAGER_ROLE; sequencer checks gate oracle usage on L2s
     * @custom:validation Caller must choose a grace period that is long enough to flush stale data
     * @custom:state-changes Updates `sequencerUptimeFeed` and `sequencerGracePeriod`
     * @custom:events Emits `SequencerFeedUpdated` with the new configuration
     * @custom:errors No custom errors; relies on AccessControl for authorization checks
     * @custom:reentrancy Not protected - no external calls beyond assigning storage and emitting an event
     * @custom:access Restricted to ORACLE_MANAGER_ROLE
     * @custom:oracle Configures an auxiliary Chainlink feed used in `getEurUsdPrice`
     */
    function setSequencerUptimeFeed(address feed, uint256 gracePeriod) external onlyRole(ORACLE_MANAGER_ROLE) {
        sequencerUptimeFeed = AggregatorV3Interface(feed);
        sequencerGracePeriod = gracePeriod;
        emit SequencerFeedUpdated(feed, gracePeriod);
    }
}
