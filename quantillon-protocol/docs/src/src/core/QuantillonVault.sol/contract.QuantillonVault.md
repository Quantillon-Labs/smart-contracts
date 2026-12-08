# QuantillonVault
[Git Source](https://github.com/Quantillon-Labs/smart-contracts/blob/083874330beb67c980851f48832ef5faa68973d3/src/core/QuantillonVault.sol)

**Inherits:**
Initializable, ReentrancyGuardUpgradeable, AccessControlUpgradeable, PausableUpgradeable, [SecureUpgradeable](/src/core/SecureUpgradeable.sol/abstract.SecureUpgradeable.md), [IVersioned](/src/interfaces/IVersioned.sol/interface.IVersioned.md)

**Title:**
QuantillonVault

**Author:**
Quantillon Protocol - Nicolas Bellengé - @chewbaccoin

Main vault managing QEURO minting against USDC collateral

Main characteristics:
- Simple USDC to QEURO swap mechanism
- USDC as input for QEURO minting
- Real-time EUR/USD price oracle integration
- Dynamic fee structure for protocol sustainability
- Emergency pause mechanism for crisis situations
- Upgradeable via UUPS pattern

Minting mechanics:
- Users swap USDC for QEURO
- QEURO is minted based on EUR/USD exchange rate
- Minting fees charged for protocol revenue
- Simple 1:1 exchange with price conversion
- Price deviation protection prevents flash loan manipulation
- Block-based validation ensures price freshness

Redemption mechanics:
- Users can redeem QEURO back to USDC
- Redemption based on current EUR/USD exchange rate
- Protocol fees charged on redemptions
- USDC returned to user after fee deduction
- Same price deviation protection as minting
- Consistent security across all operations

Risk management:
- Real-time price monitoring
- Emergency pause capabilities
- Slippage protection on swaps
- Flash loan attack prevention via price deviation checks
- Block-based price manipulation detection
- Comprehensive oracle validation and fallback mechanisms

Fee structure:
- Minting fees for creating QEURO
- Redemption fees for converting QEURO back to USDC
- Dynamic fee adjustment based on market conditions

Security features:
- Role-based access control for all critical operations
- Reentrancy protection for all external calls
- Emergency pause mechanism for crisis situations
- Upgradeable architecture for future improvements
- Secure collateral management
- Oracle price validation
- Flash loan protection through price deviation checks
- Block-based price update validation
- Comprehensive price manipulation attack prevention

Integration points:
- QEURO token for minting and burning
- USDC for collateral deposits and withdrawals
- Chainlink oracle for EUR/USD price feeds
- Vault math library for precise calculations

**Note:**
security-contact: team@quantillon.money


## Constants
### GOVERNANCE_ROLE
Role for governance operations (parameter updates, emergency actions)

keccak256 hash avoids role collisions with other contracts

Should be assigned to governance multisig or DAO


```solidity
bytes32 public constant GOVERNANCE_ROLE = keccak256("GOVERNANCE_ROLE")
```


### EMERGENCY_ROLE
Role for emergency operations (pause)

keccak256 hash avoids role collisions with other contracts

Should be assigned to emergency multisig


```solidity
bytes32 public constant EMERGENCY_ROLE = keccak256("EMERGENCY_ROLE")
```


### VAULT_OPERATOR_ROLE
Role for vault operators (UserPool) to trigger Aave deployments

keccak256 hash avoids role collisions with other contracts

Should be assigned to UserPool contract


```solidity
bytes32 public constant VAULT_OPERATOR_ROLE = keccak256("VAULT_OPERATOR_ROLE")
```


### YIELD_DISTRIBUTOR_ROLE
Role allowed to credit harvested user yield into stQEURO vaults.


```solidity
bytes32 public constant YIELD_DISTRIBUTOR_ROLE = keccak256("YIELD_DISTRIBUTOR_ROLE")
```


### MAX_PRICE_DEVIATION
Maximum allowed price deviation between consecutive price updates (in basis points)

Prevents flash loan price manipulation attacks

200 basis points = 2% maximum deviation


```solidity
uint256 private constant MAX_PRICE_DEVIATION = 200
```


### MIN_BLOCKS_BETWEEN_UPDATES
Minimum number of blocks required between price updates for deviation checks

Prevents manipulation within the same block


```solidity
uint256 private constant MIN_BLOCKS_BETWEEN_UPDATES = 1
```


### MIN_COLLATERALIZATION_RATIO_FOR_MINTING

```solidity
uint256 private constant MIN_COLLATERALIZATION_RATIO_FOR_MINTING = 105e18
```


### CRITICAL_COLLATERALIZATION_RATIO_BPS

```solidity
uint256 private constant CRITICAL_COLLATERALIZATION_RATIO_BPS = 10100
```


### MIN_ALLOWED_COLLATERALIZATION_RATIO

```solidity
uint256 private constant MIN_ALLOWED_COLLATERALIZATION_RATIO = 101e18
```


### MIN_ALLOWED_CRITICAL_RATIO

```solidity
uint256 private constant MIN_ALLOWED_CRITICAL_RATIO = 100e18
```


### QEURO_DUST_THRESHOLD
QEURO supply at or below 1e-6 QEURO is unredeemable rounding dust and is treated as
empty only by pre-operation status checks. Projected mint collateralization still uses
the full raw supply, so this tolerance cannot bypass the post-mint 105% floor. Keep this
boundary aligned with HedgerPool.QEURO_DUST_THRESHOLD.


```solidity
uint256 private constant QEURO_DUST_THRESHOLD = 1e12
```


### MAX_HEDGER_REWARD_FEE_SPLIT
Maximum value allowed for hedgerRewardFeeSplit


```solidity
uint256 private constant MAX_HEDGER_REWARD_FEE_SPLIT = 1e18
```


### DEV_MODE_DELAY
Minimum delay before a proposed dev-mode change takes effect


```solidity
uint256 private constant DEV_MODE_DELAY = 48 hours
```


## State Variables
### qeuro
QEURO token contract for minting and burning

Used for all QEURO minting and burning operations

Should be the official QEURO token contract


```solidity
IQEUROToken public qeuro
```


### usdc
USDC token used as collateral

Used for all collateral deposits, withdrawals, and fee payments

Should be the official USDC contract on the target network


```solidity
IERC20 public usdc
```


### oracle
Oracle contract for EUR/USD price feeds (Chainlink or Stork via router)

Provides real-time EUR/USD exchange rates for minting and redemption

Used for price calculations in swap operations


```solidity
IOracle public oracle
```


### hedgerPool
HedgerPool contract for collateralization checks

Used to verify protocol has sufficient hedging positions before minting QEURO

Ensures protocol is properly collateralized by hedgers


```solidity
IHedgerPool public hedgerPool
```


### userPool
UserPool contract for user deposit tracking

Used to get total user deposits for collateralization ratio calculations

Required for accurate protocol collateralization assessment


```solidity
IUserPool public userPool
```


### treasury
Treasury address for ETH recovery

SECURITY: Only this address can receive ETH from recoverETH function


```solidity
address public treasury
```


### feeCollector
Fee collector contract for protocol fees

Centralized fee collection and distribution


```solidity
address public feeCollector
```


### _flashLoanBalanceBefore
USDC balance before flash loan check (used by flashLoanProtection modifier)


```solidity
uint256 private _flashLoanBalanceBefore
```


### defaultStakingVaultId
Default vault id used for automatic deployment after minting.


```solidity
uint256 public defaultStakingVaultId
```


### totalUsdcInExternalVaults
Total principal deployed across all external staking vaults.


```solidity
uint256 public totalUsdcInExternalVaults
```


### stakingVaultAdapterById
External staking vault adapter by vault id.


```solidity
mapping(uint256 => IExternalStakingVault) private stakingVaultAdapterById
```


### principalUsdcByVaultId
Tracked principal deployed to each external staking vault.


```solidity
mapping(uint256 => uint256) private principalUsdcByVaultId
```


### stakingVaultActiveById
Active flag for configured external staking vault ids.


```solidity
mapping(uint256 => bool) private stakingVaultActiveById
```


### redemptionPriorityVaultIds
Ordered list of active vault ids used for redemption liquidity sourcing.


```solidity
uint256[] private redemptionPriorityVaultIds
```


### stQEUROFactory
stQEURO factory used to register this vault's staking token.


```solidity
address public stQEUROFactory
```


### stQEUROTokenByVaultId
stQEURO token address registered per vault id.


```solidity
mapping(uint256 => address) public stQEUROTokenByVaultId
```


### mintFee
Protocol fee charged on minting QEURO

Fee denominated in 1e18 precision — 1e16 = 1%, 1e18 = 100% (NOT basis points)

Revenue source for the protocol


```solidity
uint256 public mintFee
```


### redemptionFee
Protocol fee charged on redeeming QEURO

Fee denominated in 1e18 precision — 1e16 = 1%, 1e18 = 100% (NOT basis points)

Revenue source for the protocol


```solidity
uint256 public redemptionFee
```


### hedgerRewardFeeSplit
Share of protocol fees routed to HedgerPool reward reserve (1e18 = 100%)


```solidity
uint256 public hedgerRewardFeeSplit
```


### minCollateralizationRatioForMinting
Minimum collateralization ratio required for minting QEURO (in 1e18 precision, NOT basis points)

Example: 105000000000000000000 = 105% collateralization ratio required for minting

When protocol collateralization >= this threshold, minting is allowed

When protocol collateralization < this threshold, minting is halted

Can be updated by governance to adjust protocol risk parameters

Stored in 18 decimals format (e.g., 105000000000000000000 = 105.000000%)


```solidity
uint256 public minCollateralizationRatioForMinting
```


### criticalCollateralizationRatio
Critical collateralization ratio that triggers liquidation (in 18 decimals)

Example: 101000000000000000000 = 101.000000% collateralization ratio triggers liquidation

When protocol collateralization < this threshold, hedgers start being liquidated

Emergency threshold to protect protocol solvency

Can be updated by governance to adjust liquidation triggers

Stored in 18 decimals format (e.g., 101000000000000000000 = 101.000000%)


```solidity
uint256 public criticalCollateralizationRatio
```


### totalUsdcHeld
Total USDC held in the vault

Used for vault analytics and risk management


```solidity
uint256 public totalUsdcHeld
```


### totalMinted
Total QEURO in circulation (minted by this vault)


```solidity
uint256 public totalMinted
```


### lastValidEurUsdPrice
Last valid EUR/USD price used in operations

Used for price deviation checks to prevent manipulation


```solidity
uint256 private lastValidEurUsdPrice
```


### lastPriceUpdateBlock
Block number of the last price update

Used to ensure minimum blocks between updates for deviation checks


```solidity
uint256 private lastPriceUpdateBlock
```


### devModeEnabled
Dev mode flag to disable price caching requirements

When enabled, price deviation checks and caching requirements are skipped (dev/testing only)


```solidity
bool public devModeEnabled
```


### pendingDevMode
Pending dev-mode value awaiting the timelock delay


```solidity
bool public pendingDevMode
```


### devModePendingAt
Timestamp at which pendingDevMode may be applied (0 = no pending proposal)

Deadline in seconds, compared against block.timestamp.


```solidity
uint256 public devModePendingAt
```


### lastPriceUpdateTime
Variable to store the timestamp of the last valid price update


```solidity
uint256 private lastPriceUpdateTime
```


### fundingRateAnnualBps
Retired annual funding value; preserved exclusively for proxy storage compatibility.

Never read for allocation and never reused as the staking yield haircut.


```solidity
uint256 internal fundingRateAnnualBps
```


### lastYieldHarvestByVaultId
Timestamp of the last yield harvest+distribution per vault id (keeper idempotency).

Set lazily on the first `harvestAndDistributeVaultYield` call for a vault id.


```solidity
mapping(uint256 => uint256) internal lastYieldHarvestByVaultId
```


### hedgerYieldRecipient
Recipient of the staking yield haircut; there is no hedger base allocation.

Falls back to `treasury` when unset (address(0)).


```solidity
address internal hedgerYieldRecipient
```


### executionPricing
Optional volume-dependent execution pricing; appended for proxy storage compatibility.

Zero before coordinated activation. All ordinary mint/redeem routes use this module.


```solidity
IExecutionPricing public executionPricing
```


### hedgerStakingYieldHaircutBps
Governance share of gross earned staking yield, in bps; zero on upgrade.


```solidity
uint256 public hedgerStakingYieldHaircutBps
```


### signedExecutionEnabled
Whether the configured module requires atomic signed settlement contexts.


```solidity
bool public signedExecutionEnabled
```


## Functions
### version

Returns the semantic version of this implementation.

Pure getter (no storage slot) read through the proxy, so it reflects the deployed
implementation. Bump per semver on any change; enforced by `make check-version-bump`.
See deployments/{chainId}/versions.json for the deployed impl/commit provenance.

**Notes:**
- security: No security implications - returns a compile-time constant.

- validation: No input validation required.

- state-changes: None - pure function.

- events: None.

- errors: None.

- reentrancy: Not applicable - pure function.

- access: Public - anyone can read the version.

- oracle: No oracle dependencies.


```solidity
function version() external pure virtual override returns (string memory);
```
**Returns**

|Name|Type|Description|
|----|----|-----------|
|`<none>`|`string`|Semantic version string (e.g. "1.1.0").|


### flashLoanProtection

Modifier to protect against flash loan attacks

Uses the FlashLoanProtectionLibrary to check USDC balance consistency


```solidity
modifier flashLoanProtection() ;
```

### onlySelf


```solidity
modifier onlySelf() ;
```

### _onlySelf

Reverts unless caller is this contract.

Internal guard used by `onlySelf` for explicit self-call commit functions.

**Notes:**
- security: Prevents direct external invocation of commit-phase helpers.

- validation: Requires `msg.sender == address(this)`.

- state-changes: None.

- events: None.

- errors: Reverts with `NotAuthorized` when caller is not self.

- reentrancy: No external calls.

- access: Internal helper used by modifier.

- oracle: No oracle dependencies.


```solidity
function _onlySelf() internal view;
```

### _flashLoanProtectionBefore


```solidity
function _flashLoanProtectionBefore() private;
```

### _flashLoanProtectionAfter


```solidity
function _flashLoanProtectionAfter() private view;
```

### constructor

Constructor for QuantillonVault contract

Disables initializers for security

**Notes:**
- security: Disables initializers for security

- validation: No validation needed

- state-changes: Disables initializers

- events: No events emitted

- errors: No errors thrown

- reentrancy: No reentrancy protection needed

- access: No access restrictions

- oracle: No oracle dependencies

- oz-upgrades-unsafe-allow: constructor


```solidity
constructor() ;
```

### initialize

Initializes the vault with contracts and parameters

This function configures:
1. Access roles
2. References to external contracts
3. Default protocol parameters
4. Security (pause, reentrancy, upgrades)

**Notes:**
- security: Validates input parameters and enforces security checks

- validation: Validates input parameters and business logic constraints

- state-changes: Initializes all contract state variables

- events: Emits relevant events for state changes

- errors: Throws custom errors for invalid conditions

- reentrancy: Not protected by a reentrancy guard

- access: Restricted to initializer modifier

- oracle: No oracle dependencies


```solidity
function initialize(
    address admin,
    address _qeuro,
    address _usdc,
    address _oracle,
    address _hedgerPool,
    address _userPool,
    address _timelock,
    address _feeCollector
) public initializer;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`admin`|`address`|Address with administrator privileges|
|`_qeuro`|`address`|Address of the QEURO token contract|
|`_usdc`|`address`|Address of the USDC token contract|
|`_oracle`|`address`|Address of the Oracle contract|
|`_hedgerPool`|`address`|Address of the HedgerPool contract|
|`_userPool`|`address`|Address of the UserPool contract|
|`_timelock`|`address`|Address of the timelock contract|
|`_feeCollector`|`address`|Address of the fee collector contract|


### mintQEURO

Mints QEURO tokens by swapping USDC

Minting process:
1. Fetch EUR/USD price from oracle
2. Calculate amount of QEURO to mint
3. Transfer USDC from user
4. Update vault balances
5. Mint QEURO to user

Example: 1100 USDC → ~1000 QEURO (if EUR/USD = 1.10)
Simple swap with protocol fee applied

**Notes:**
- security: Validates input parameters and enforces security checks

- validation: Validates input parameters and business logic constraints

- state-changes: Updates contract state variables

- events: Emits relevant events for state changes

- errors: Throws custom errors for invalid conditions

- reentrancy: Protected by reentrancy guard

- access: No access restrictions

- oracle: Requires fresh oracle price data


```solidity
function mintQEURO(uint256 usdcAmount, uint256 minQeuroOut)
    external
    nonReentrant
    whenNotPaused
    flashLoanProtection;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`usdcAmount`|`uint256`|Amount of USDC to swap for QEURO|
|`minQeuroOut`|`uint256`|Minimum amount of QEURO expected (slippage protection)|


### mintQEUROToVault

Mints QEURO and routes deployed USDC to a specific external vault id.

Same mint flow as `mintQEURO`, but with explicit target vault routing.

**Notes:**
- security: Protected by pause and reentrancy guards.

- validation: Reverts on invalid routing id, slippage, oracle, or collateral checks.

- state-changes: Updates mint accounting, fee routing, and optional external vault principal.

- events: Emits mint and vault deployment events in downstream flow.

- errors: Reverts on invalid inputs, oracle/CR checks, or integration failures.

- reentrancy: Guarded by `nonReentrant`.

- access: Public.

- oracle: Requires valid oracle reads in mint flow.


```solidity
function mintQEUROToVault(uint256 usdcAmount, uint256 minQeuroOut, uint256 vaultId)
    external
    nonReentrant
    whenNotPaused
    flashLoanProtection;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`usdcAmount`|`uint256`|Amount of USDC provided by caller (6 decimals).|
|`minQeuroOut`|`uint256`|Minimum acceptable QEURO output (18 decimals).|
|`vaultId`|`uint256`|Target staking vault id (0 disables auto-deploy routing).|


### mintAndStakeQEURO

Mints QEURO then stakes it into the stQEURO token for the selected vault id.

Executes mint flow to this contract, stakes into `stQEUROTokenByVaultId[vaultId]`, then transfers stQEURO to caller.

**Notes:**
- security: Protected by pause and reentrancy guards.

- validation: Reverts on invalid vault id/token, slippage, and staking failures.

- state-changes: Updates mint accounting, optional external deployment, and stQEURO balances.

- events: Emits mint/deployment events and staking token events downstream.

- errors: Reverts on mint, routing, approval, staking, or transfer failures.

- reentrancy: Guarded by `nonReentrant`.

- access: Public.

- oracle: Requires valid oracle reads in mint flow.


```solidity
function mintAndStakeQEURO(uint256 usdcAmount, uint256 minQeuroOut, uint256 vaultId, uint256 minStQEUROOut)
    external
    nonReentrant
    whenNotPaused
    flashLoanProtection
    returns (uint256 qeuroMinted, uint256 stQEUROMinted);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`usdcAmount`|`uint256`|Amount of USDC provided by caller (6 decimals).|
|`minQeuroOut`|`uint256`|Minimum acceptable QEURO output from mint (18 decimals).|
|`vaultId`|`uint256`|Target staking vault id used for routing and stQEURO token selection.|
|`minStQEUROOut`|`uint256`|Minimum acceptable stQEURO output from staking.|

**Returns**

|Name|Type|Description|
|----|----|-----------|
|`qeuroMinted`|`uint256`|QEURO minted before staking.|
|`stQEUROMinted`|`uint256`|stQEURO minted and sent to caller.|


### _mintQEUROFlow

Shared mint pipeline used by mint entrypoints.

Validates routing/oracle/collateral constraints, computes outputs, then dispatches commit phase.

**Notes:**
- security: Enforces protocol collateralization, price deviation, and vault routing checks.

- validation: Reverts on invalid addresses/amounts, invalid routing, or failed risk checks.

- state-changes: Performs no direct writes until commit dispatch; writes occur in commit helper.

- events: Emits no events directly; commit helper emits mint/deployment events.

- errors: Reverts on any failed validation or risk check.

- reentrancy: Called from guarded external entrypoints.

- access: Internal helper.

- oracle: Uses live oracle reads for mint pricing and checks.


```solidity
function _mintQEUROFlow(
    address payer,
    address qeuroRecipient,
    uint256 usdcAmount,
    uint256 minQeuroOut,
    uint256 targetVaultId
) internal returns (uint256 qeuroToMint);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`payer`|`address`|Address funding the USDC transfer.|
|`qeuroRecipient`|`address`|Address receiving minted QEURO.|
|`usdcAmount`|`uint256`|Amount of USDC provided (6 decimals).|
|`minQeuroOut`|`uint256`|Minimum acceptable QEURO output (18 decimals).|
|`targetVaultId`|`uint256`|Vault id to auto-deploy net USDC principal into (0 disables routing).|

**Returns**

|Name|Type|Description|
|----|----|-----------|
|`qeuroToMint`|`uint256`|Final QEURO amount to mint.|


### _dispatchMintCommit

Dispatches mint commit through explicit self-call.

Preserves separation between validation/read phase and commit/interactions phase.

**Notes:**
- security: Uses `onlySelf`-guarded commit entrypoint.

- validation: Assumes payload was prepared by validated mint flow.

- state-changes: No direct state changes in dispatcher.

- events: No direct events in dispatcher.

- errors: Propagates commit-phase revert reasons.

- reentrancy: Called from guarded parent flow.

- access: Internal helper.

- oracle: No direct oracle reads.


```solidity
function _dispatchMintCommit(MintCommitPayload memory payload) internal;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`payload`|`MintCommitPayload`|Packed mint commit payload.|


### _validateMintRouting

Validates mint routing parameters for external vault deployment.

`targetVaultId == 0` is allowed and means no auto-deploy.

**Notes:**
- security: Ensures routing only targets active, configured adapters.

- validation: Reverts when non-zero vault id is inactive or adapter is unset.

- state-changes: No state changes.

- events: No events emitted.

- errors: Reverts with `InvalidVault` or `ZeroAddress` for invalid routing.

- reentrancy: Not applicable for view function.

- access: Internal helper.

- oracle: No oracle dependencies.


```solidity
function _validateMintRouting(uint256 targetVaultId) internal view;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`targetVaultId`|`uint256`|Vault id requested for principal deployment.|


### _getValidatedMintPrices

Fetches and validates oracle prices required for minting.

Reads EUR/USD and USDC/USD and verifies both are valid/non-zero.

**Notes:**
- security: Rejects invalid oracle outputs before mint accounting.

- validation: Reverts when oracle flags invalid or returns zero USDC/USD.

- state-changes: No state changes.

- events: No events emitted.

- errors: Reverts with `InvalidOraclePrice`.

- reentrancy: External oracle reads only.

- access: Internal helper.

- oracle: Requires live oracle reads.


```solidity
function _getValidatedMintPrices() internal returns (uint256 eurUsdPrice, bool isValid);
```
**Returns**

|Name|Type|Description|
|----|----|-----------|
|`eurUsdPrice`|`uint256`|Validated EUR/USD price.|
|`isValid`|`bool`|Validity flag returned by oracle for EUR/USD.|


### _enforceMintEligibility

Enforces protocol-level mint eligibility constraints.

Requires initialized price cache, active hedger liquidity, and collateralization allowance.
The collateralization gate is evaluated against the supplied live `eurUsdPrice` (not the
cached price) so the binding mint decision is consistent with the price used for the rest
of the mint computation. The public `canMint()` view remains a cached-price advisory.

**Notes:**
- security: Prevents minting when safety prerequisites are unmet.

- validation: Reverts when cache is uninitialized, no hedger liquidity, or CR check fails.

- state-changes: No state changes.

- events: No events emitted.

- errors: Reverts with protocol-specific eligibility errors.

- reentrancy: Not applicable for view helper.

- access: Internal helper.

- oracle: Uses the supplied live EUR/USD price for the collateralization gate.


```solidity
function _enforceMintEligibility(uint256 eurUsdPrice) internal view;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`eurUsdPrice`|`uint256`|Live, validated EUR/USD price used to value QEURO debt for the CR gate (18 decimals).|


### _enforcePriceDeviation

Enforces the EUR/USD deviation guard unless dev mode is enabled.

Compares live price vs cached baseline and reverts when deviation exceeds the configured
threshold. Shared by the mint and redeem flows so the guard exists once.

**Notes:**
- security: Blocks mint/redeem during abnormal price moves outside policy limits.

- validation: Reverts with `ExcessiveSlippage` when deviation rule is violated.

- state-changes: No state changes.

- events: Emits `PriceDeviationDetected` before reverting on violation.

- errors: Reverts with `ExcessiveSlippage`.

- reentrancy: No external calls besides pure library logic.

- access: Internal helper.

- oracle: Uses provided live oracle price and cached baseline.


```solidity
function _enforcePriceDeviation(uint256 eurUsdPrice) internal;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`eurUsdPrice`|`uint256`|Current validated EUR/USD price.|


### _computeMintAmounts

Computes mint fee, net USDC, and QEURO output.

Applies configured mint fee and slippage floor against `minQeuroOut`.

**Notes:**
- security: Enforces minimum-output slippage protection.

- validation: Reverts when computed output is below `minQeuroOut`.

- state-changes: No state changes.

- events: No events emitted.

- errors: Reverts with `ExcessiveSlippage`.

- reentrancy: Not applicable for pure arithmetic helper.

- access: Internal helper.

- oracle: Uses supplied validated oracle input.


```solidity
function _computeMintAmounts(uint256 usdcAmount, uint256 eurUsdPrice, uint256 minQeuroOut)
    internal
    returns (uint256 fee, uint256 netAmount, uint256 qeuroToMint);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`usdcAmount`|`uint256`|Gross USDC input (6 decimals).|
|`eurUsdPrice`|`uint256`|Validated EUR/USD price.|
|`minQeuroOut`|`uint256`|Minimum acceptable QEURO output.|

**Returns**

|Name|Type|Description|
|----|----|-----------|
|`fee`|`uint256`|Protocol fee deducted from `usdcAmount`.|
|`netAmount`|`uint256`|Net USDC backing minted QEURO.|
|`qeuroToMint`|`uint256`|QEURO output to mint.|


### _enforceProjectedCollateralizationFloor

Projected-CR guard against an arbitrary floor (18-dec ratio).

The mint path uses the 105% minting floor, but the yield-credit path must
NOT — crediting yield adds fully-backed collateral (1:1), so it can only pull
CR toward 100% and can never make the protocol under-backed. Gating it on the
mint floor would make yield undistributable whenever CR sits at the floor
(the natural equilibrium), so yield crediting uses a 100% fully-backed floor.

**Notes:**
- security: Reverts the caller if the projected CR would fall below minRatio

- validation: Reverts on zero projected backing requirement

- state-changes: None - view function

- events: None

- errors: InsufficientCollateralization / InvalidAmount

- reentrancy: Not applicable - view function

- access: Internal

- oracle: Consumes the supplied validated price; no direct oracle read


```solidity
function _enforceProjectedCollateralizationFloor(
    uint256 netAmount,
    uint256 qeuroToMint,
    uint256 eurUsdPrice,
    uint256 minRatio
) internal view;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`netAmount`|`uint256`|Net USDC added by the operation (6 decimals)|
|`qeuroToMint`|`uint256`|QEURO to be minted by the operation (18 decimals)|
|`eurUsdPrice`|`uint256`|Live EUR/USD price used to value QEURO debt (18 decimals)|
|`minRatio`|`uint256`|Minimum acceptable projected CR (18-dec ratio, e.g. 105e18)|


### _mintQEUROCommit

Commits mint flow effects/interactions after validation phase

Called via explicit self-call from `mintQEURO` to separate validation and commit phases.

**Notes:**
- security: Restricted by `onlySelf`; executed from `nonReentrant` parent flow

- validation: Assumes caller already validated collateralization and oracle constraints

- state-changes: Updates vault accounting, oracle cache timestamps, and optional Aave principal tracker

- events: Emits `QEUROminted` and potentially downstream fee/yield events

- errors: Token, hedger sync, fee routing, and Aave operations may revert

- reentrancy: Structured CEI commit path called from guarded parent

- access: External self-call entrypoint only

- oracle: Uses pre-validated oracle price input


```solidity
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
) external onlySelf;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`payer`|`address`|User receiving freshly minted QEURO|
|`qeuroRecipient`|`address`|Address receiving minted QEURO output.|
|`usdcAmount`|`uint256`|Gross USDC transferred in|
|`fee`|`uint256`|Protocol fee portion from `usdcAmount`|
|`netAmount`|`uint256`|Net USDC credited to collateral after fees|
|`qeuroToMint`|`uint256`|QEURO amount to mint for `minter`|
|`eurUsdPrice`|`uint256`|Validated EUR/USD price used for accounting cache|
|`isValidPrice`|`bool`|Whether oracle read used for cache timestamp was valid|
|`targetVaultId`|`uint256`|Target vault id for optional auto-deployment (`0` disables deployment).|


### _autoDeployToVault

Internal function to auto-deploy USDC to Aave after minting

Uses strict CEI ordering and lets failures revert to preserve accounting integrity

**Notes:**
- security: Updates accounting before external interaction to remove reentrancy windows

- validation: Validates MockAaveVault is set and amount > 0

- state-changes: Updates totalUsdcHeld and totalUsdcInAave before calling MockAaveVault

- events: Emits UsdcDeployedToAave on success

- errors: Reverts on failed deployment or invalid Aave return value

- reentrancy: Not protected - internal function only

- access: Internal function - no access restrictions

- oracle: No oracle dependencies


```solidity
function _autoDeployToVault(uint256 vaultId, uint256 usdcAmount) internal;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`vaultId`|`uint256`|Target external vault id for deployment.|
|`usdcAmount`|`uint256`|Amount of USDC to deploy (6 decimals)|


### redeemQEURO

Redeems QEURO for USDC - automatically routes to normal or liquidation mode

Redeem process:
1. Check if protocol is in liquidation mode (CR <= 101%)
2. If liquidation mode: use pro-rata distribution based on actual USDC in vault
- Payout = (qeuroAmount / totalSupply) * totalVaultUsdc
- Hedger loses margin proportionally: (qeuroAmount / totalSupply) * hedgerMargin
- Fees are always applied using `redemptionFee`
3. If normal mode: use oracle price with standard fees
4. Burn QEURO and transfer USDC

**Notes:**
- security: Validates input parameters and enforces security checks

- validation: Validates input parameters and business logic constraints

- state-changes: Updates contract state variables

- events: Emits QEURORedeemed or LiquidationRedeemed based on mode

- errors: Throws custom errors for invalid conditions

- reentrancy: Protected by reentrancy guard

- access: No access restrictions

- oracle: Requires fresh oracle price data

- security: No flash loan protection needed - legitimate redemption operation


```solidity
function redeemQEURO(uint256 qeuroAmount, uint256 minUsdcOut) external nonReentrant whenNotPaused;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`qeuroAmount`|`uint256`|Amount of QEURO to swap for USDC|
|`minUsdcOut`|`uint256`|Minimum amount of USDC expected|


### _dispatchRedeemCommit

Dispatches redeem commit through explicit self-call.

Preserves separation between validation/read phase and commit/interactions phase.

**Notes:**
- security: Uses `onlySelf`-guarded commit entrypoint.

- validation: Assumes payload was prepared by validated redeem flow.

- state-changes: No direct state changes in dispatcher.

- events: No direct events in dispatcher.

- errors: Propagates commit-phase revert reasons.

- reentrancy: Called from guarded parent flow.

- access: Internal helper.

- oracle: No direct oracle reads.


```solidity
function _dispatchRedeemCommit(RedeemCommitPayload memory payload) internal;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`payload`|`RedeemCommitPayload`|Packed redeem commit payload.|


### _redeemQEUROCommit

Commits normal-mode redemption effects/interactions after validation

Called via explicit self-call from `redeemQEURO`.

**Notes:**
- security: Restricted by `onlySelf`; called from `nonReentrant` parent flow

- validation: Reverts if held liquidity is insufficient or mint tracker underflows

- state-changes: Updates collateral/mint trackers and price cache

- events: Emits `QEURORedeemed` and downstream fee routing events

- errors: Reverts on insufficient balances, token failures, or downstream integration failures

- reentrancy: CEI commit path invoked from guarded parent

- access: External self-call entrypoint only

- oracle: Uses pre-validated oracle price input


```solidity
function _redeemQEUROCommit(
    address redeemer,
    uint256 qeuroAmount,
    uint256 usdcToReturn,
    uint256 netUsdcToReturn,
    uint256 fee,
    uint256 eurUsdPrice,
    bool isValidPrice,
    uint256 externalWithdrawalAmount
) external onlySelf;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`redeemer`|`address`|User redeeming QEURO|
|`qeuroAmount`|`uint256`|QEURO amount burned from `redeemer`|
|`usdcToReturn`|`uint256`|Gross USDC redemption amount before fee transfer split|
|`netUsdcToReturn`|`uint256`|Net USDC transferred to the redeemer|
|`fee`|`uint256`|Protocol fee amount from redemption|
|`eurUsdPrice`|`uint256`|Validated EUR/USD price used for cache update|
|`isValidPrice`|`bool`|Whether oracle read used for cache timestamp was valid|
|`externalWithdrawalAmount`|`uint256`|Planned USDC amount to source from Aave (if needed)|


### _redeemLiquidationMode

Internal function for liquidation mode redemption (pro-rata based on actual USDC)

Internal function to handle QEURO redemption in liquidation mode (CR ≤ 101%)

Called by redeemQEURO when protocol is in liquidation mode (CR <= 101%)

Key formulas:
- Payout = (qeuroAmount / totalSupply) * totalVaultUsdc (actual USDC, not market value)
- Hedger loss = (qeuroAmount / totalSupply) * hedgerMargin (proportional margin reduction)
- Fees applied using `redemptionFee`

Called by redeemQEURO when protocol enters liquidation mode
Liquidation Mode Formulas:
1. userPayout = (qeuroAmount / totalQEUROSupply) × totalVaultUSDC
- Pro-rata distribution based on actual USDC, NOT fair value
- If CR < 100%, users take a haircut
- If CR > 100%, users receive a small premium
2. hedgerLoss = (qeuroAmount / totalQEUROSupply) × hedgerMargin
- Hedger absorbs proportional margin loss
- Recorded via hedgerPool.recordLiquidationRedeem()
In liquidation mode, hedger's unrealizedPnL = -margin (all margin at risk).

**Notes:**
- security: Internal function - handles liquidation redemptions with pro-rata distribution

- validation: Validates totalSupply > 0, oracle price valid, usdcPayout >= minUsdcOut, sufficient balance

- state-changes: Reduces totalUsdcHeld, totalMinted, calls hedgerPool.recordLiquidationRedeem

- events: Emits LiquidationRedeemed

- errors: Reverts with InvalidAmount, InvalidOraclePrice, ExcessiveSlippage, InsufficientBalance

- reentrancy: Protected by CEI pattern - state changes before external calls

- access: Internal function - called by redeemQEURO

- oracle: Requires valid EUR/USD price from oracle


```solidity
function _redeemLiquidationMode(
    uint256 qeuroAmount,
    uint256 minUsdcOut,
    uint256 collateralizationRatioBps,
    uint256 eurUsdPrice,
    bool isValidPrice
) internal;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`qeuroAmount`|`uint256`|Amount of QEURO to redeem (18 decimals)|
|`minUsdcOut`|`uint256`|Minimum USDC expected (slippage protection)|
|`collateralizationRatioBps`|`uint256`|Current CR in basis points (for event emission)|
|`eurUsdPrice`|`uint256`|Live, validated EUR/USD price routed in from `redeemQEURO` (18 decimals)|
|`isValidPrice`|`bool`|Validity flag for the routed oracle price, used for cache timestamping|


### _redeemLiquidationCommit

Commits liquidation-mode redemption effects/interactions

Called from `_redeemLiquidationMode`.

**Notes:**
- security: Called from guarded liquidation flow

- validation: Reverts on insufficient balances or mint tracker underflow

- state-changes: Updates collateral/mint trackers and notifies hedger pool liquidation accounting

- events: Emits `LiquidationRedeemed` and downstream fee routing events

- errors: Reverts on balance/transfer/integration failures

- reentrancy: CEI commit path invoked from `nonReentrant` parent

- access: Internal helper

- oracle: No direct oracle reads (uses precomputed inputs)


```solidity
function _redeemLiquidationCommit(LiquidationCommitParams memory params) internal;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`params`|`LiquidationCommitParams`|Packed liquidation commit values|


### _planExternalVaultWithdrawal

Calculates required Aave withdrawal to satisfy a USDC payout

Returns zero when vault-held USDC already covers `requiredUsdc`.

**Notes:**
- security: Enforces that Aave vault is configured before planning an Aave-backed withdrawal

- validation: Reverts with `InsufficientBalance` when deficit exists and Aave is not configured

- state-changes: None

- events: None

- errors: Reverts with `InsufficientBalance` when no Aave source exists for deficit

- reentrancy: No external calls

- access: Internal helper

- oracle: No oracle dependencies


```solidity
function _planExternalVaultWithdrawal(uint256 requiredUsdc) internal view returns (uint256 vaultWithdrawalAmount);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`requiredUsdc`|`uint256`|Target USDC amount that must be available in vault balance|

**Returns**

|Name|Type|Description|
|----|----|-----------|
|`vaultWithdrawalAmount`|`uint256`|Additional USDC that should be sourced from Aave|


### _calculateLiquidationFees

Calculates liquidation fees from gross liquidation payout.

Fees are always applied in liquidation mode: `fee = usdcPayout * redemptionFee / 1e18`.

**Notes:**
- security: View only

- validation: Uses current `redemptionFee` in 1e18 precision

- state-changes: None

- events: None

- errors: None

- reentrancy: None

- access: Internal

- oracle: None


```solidity
function _calculateLiquidationFees(uint256 usdcPayout) internal view returns (uint256 fee, uint256 netPayout);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`usdcPayout`|`uint256`|Gross payout amount|

**Returns**

|Name|Type|Description|
|----|----|-----------|
|`fee`|`uint256`|Fee amount|
|`netPayout`|`uint256`|Net payout after fees|


### _notifyHedgerPoolLiquidation

Notifies hedger pool of liquidation redemption for margin adjustment.

When hedger collateral exists, this call is atomic and must succeed.
It is skipped only when HedgerPool is unset or has zero collateral.

**Notes:**
- security: Reverts liquidation flow if HedgerPool call fails while collateral exists

- validation: Skips only when HedgerPool is zero or totalMargin is 0

- state-changes: HedgerPool state via recordLiquidationRedeem

- events: Via HedgerPool

- errors: Bubbles HedgerPool errors in atomic path

- reentrancy: External call to HedgerPool

- access: Internal

- oracle: None


```solidity
function _notifyHedgerPoolLiquidation(uint256 qeuroAmount, uint256 totalSupply) internal;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`qeuroAmount`|`uint256`|Amount of QEURO being redeemed|
|`totalSupply`|`uint256`|Total QEURO supply for pro-rata calculation|


### _transferLiquidationFees

Transfers liquidation fees to fee collector if applicable

Approves USDC to FeeCollector and calls collectFees; no-op if fees disabled or fee is 0

**Notes:**
- security: Requires approve and collectFees to succeed

- validation: `fee > 0`

- state-changes: USDC balance of feeCollector

- events: Via FeeCollector

- errors: TokenTransferFailed if approve fails

- reentrancy: External call to FeeCollector

- access: Internal

- oracle: None


```solidity
function _transferLiquidationFees(uint256 fee) internal;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`fee`|`uint256`|Fee amount to transfer|


### isProtocolCollateralized

Retrieves the vault's global metrics

Checks if the protocol is properly collateralized by hedgers

Returns comprehensive vault metrics for monitoring and analytics

Public view function to check collateralization status

**Notes:**
- security: Validates input parameters and enforces security checks

- validation: Validates input parameters and business logic constraints

- state-changes: No state changes

- events: No events emitted

- errors: No errors thrown

- reentrancy: No reentrancy protection needed

- access: No access restrictions

- oracle: No oracle dependencies

- security: No security validations required - view function

- validation: No input validation required - view function

- state-changes: No state changes - view function only

- events: No events emitted

- errors: No errors thrown - safe view function

- reentrancy: Not applicable - view function

- access: Public - anyone can check collateralization status

- oracle: No oracle dependencies


```solidity
function isProtocolCollateralized() external view returns (bool isCollateralized, uint256 totalMargin);
```
**Returns**

|Name|Type|Description|
|----|----|-----------|
|`isCollateralized`|`bool`|True if protocol has active hedging positions|
|`totalMargin`|`uint256`|Total margin in HedgerPool (0 if not set)|


### updateParameters

Updates the vault parameters (governance only)

Safety constraints:
- Fees <= 5% (user protection)

**Notes:**
- security: Validates input parameters and enforces security checks

- validation: Validates input parameters and business logic constraints

- state-changes: Updates contract state variables

- events: Emits relevant events for state changes

- errors: Throws custom errors for invalid conditions

- reentrancy: Not protected by a reentrancy guard

- access: Restricted to GOVERNANCE_ROLE

- oracle: No oracle dependencies


```solidity
function updateParameters(uint256 _mintFee, uint256 _redemptionFee) external onlyRole(GOVERNANCE_ROLE);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`_mintFee`|`uint256`|New minting fee (1e18 precision, 1e18 = 100%)|
|`_redemptionFee`|`uint256`|New redemption fee (1e18 precision, 1e18 = 100%)|


### updateHedgerRewardFeeSplit

Updates the fee share routed to HedgerPool reward reserve.

Governance-controlled split applied in `_routeProtocolFees`.

**Notes:**
- security: Restricted to governance and bounded by max split constant.

- validation: Reverts when `newSplit` exceeds `MAX_HEDGER_REWARD_FEE_SPLIT`.

- state-changes: Updates `hedgerRewardFeeSplit`.

- events: Emits `HedgerRewardFeeSplitUpdated`.

- errors: Reverts with `ConfigValueTooHigh` on invalid split.

- reentrancy: Not applicable - simple state update.

- access: Restricted to `GOVERNANCE_ROLE`.

- oracle: No oracle interaction.


```solidity
function updateHedgerRewardFeeSplit(uint256 newSplit) external onlyRole(GOVERNANCE_ROLE);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`newSplit`|`uint256`|Share in 1e18 precision (1e18 = 100%).|


### updateCollateralizationThresholds

Updates the collateralization thresholds (governance only)

Safety constraints:
- minCollateralizationRatioForMinting >= 101000000000000000000 (101.000000% minimum = 101 * 1e18)
- criticalCollateralizationRatio <= minCollateralizationRatioForMinting
- criticalCollateralizationRatio >= 100000000000000000000 (100.000000% minimum = 100 * 1e18)

**Notes:**
- security: Validates input parameters and enforces security checks

- validation: Validates input parameters and business logic constraints

- state-changes: Updates contract state variables

- events: Emits relevant events for state changes

- errors: Throws custom errors for invalid conditions

- reentrancy: Not protected by a reentrancy guard

- access: Restricted to GOVERNANCE_ROLE

- oracle: No oracle dependencies


```solidity
function updateCollateralizationThresholds(
    uint256 _minCollateralizationRatioForMinting,
    uint256 _criticalCollateralizationRatio
) external onlyRole(GOVERNANCE_ROLE);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`_minCollateralizationRatioForMinting`|`uint256`|New minimum collateralization ratio for minting (in 18 decimals)|
|`_criticalCollateralizationRatio`|`uint256`|New critical collateralization ratio for liquidation (in 18 decimals)|


### updateOracle

Updates the oracle address

Updates the oracle contract address for price feeds

**Notes:**
- security: Validates input parameters and enforces security checks

- validation: Reverts if the new oracle is the zero address

- state-changes: Updates the oracle address

- events: Emits OracleUpdated(oldOracle, newOracle)

- errors: Throws InvalidOracle if the new oracle is the zero address

- reentrancy: Not protected - single state write, no external calls

- access: Restricted to GOVERNANCE_ROLE

- oracle: Sets the oracle address; does not read price data


```solidity
function updateOracle(address _oracle) external onlyRole(GOVERNANCE_ROLE);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`_oracle`|`address`|New oracle address|


### updateHedgerPool

Updates the HedgerPool address

Updates the HedgerPool contract address for collateralization checks

**Notes:**
- security: Validates input parameters and enforces security checks

- validation: Validates input parameters and business logic constraints

- state-changes: Updates contract state variables

- events: No events emitted

- errors: Throws custom errors for invalid conditions

- reentrancy: Not protected by a reentrancy guard

- access: Restricted to GOVERNANCE_ROLE

- oracle: No oracle dependencies


```solidity
function updateHedgerPool(address _hedgerPool) external onlyRole(GOVERNANCE_ROLE);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`_hedgerPool`|`address`|New HedgerPool address|


### updateUserPool

Updates the UserPool address

Updates the UserPool contract address for user deposit tracking

**Notes:**
- security: Validates input parameters and enforces security checks

- validation: Validates input parameters and business logic constraints

- state-changes: Updates contract state variables

- events: No events emitted

- errors: Throws custom errors for invalid conditions

- reentrancy: Not protected by a reentrancy guard

- access: Restricted to GOVERNANCE_ROLE

- oracle: No oracle dependencies


```solidity
function updateUserPool(address _userPool) external onlyRole(GOVERNANCE_ROLE);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`_userPool`|`address`|New UserPool address|


### updateFeeCollector

Updates the fee collector address

Only governance role can update the fee collector address

**Notes:**
- security: Validates address is not zero before updating

- validation: Ensures _feeCollector is not address(0)

- state-changes: Updates feeCollector state variable

- events: No events emitted

- errors: Reverts if _feeCollector is address(0)

- reentrancy: No reentrancy risk, simple state update

- access: Restricted to GOVERNANCE_ROLE

- oracle: No oracle dependencies


```solidity
function updateFeeCollector(address _feeCollector) external onlyRole(GOVERNANCE_ROLE);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`_feeCollector`|`address`|New fee collector address|


### setStakingVault

Configures adapter and activation status for a vault id.

Governance management entrypoint for external staking vault routing.

**Notes:**
- security: Restricted to `GOVERNANCE_ROLE`.

- validation: Reverts on zero vault id or zero adapter address.

- state-changes: Updates adapter mapping and active-status mapping for `vaultId`.

- events: Emits `StakingVaultConfigured`.

- errors: Reverts with `InvalidVault` or `ZeroAddress`.

- reentrancy: No reentrancy-sensitive external calls.

- access: Governance-only.

- oracle: No oracle dependencies.


```solidity
function setStakingVault(uint256 vaultId, address adapter, bool active) external onlyRole(GOVERNANCE_ROLE);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`vaultId`|`uint256`|Vault id to configure.|
|`adapter`|`address`|Adapter contract implementing `IExternalStakingVault`.|
|`active`|`bool`|Activation flag controlling whether vault id is eligible for routing.|


### realizeExternalLoss

Records a loss of externally deployed principal.

The loss is socialised through the vault collateral account; hedger margin is
untouched and the existing collateralization/liquidation rules apply.

**Notes:**
- security: Governance-only accounting correction.

- validation: Requires a configured adapter and a lower reported underlying value.

- state-changes: Reduces tracked external principal and aggregate external collateral.

- events: Emits `ExternalVaultLossRealized`.

- errors: InvalidVault, ZeroAddress, or InvalidCondition.

- reentrancy: Adapter read is view-only.

- access: Governance role.

- oracle: No oracle dependency.


```solidity
function realizeExternalLoss(uint256 vaultId) external onlyRole(GOVERNANCE_ROLE);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`vaultId`|`uint256`|External vault identifier.|


### setDefaultStakingVaultId

Sets default vault id used for mint routing and fallback redemption priority.

`vaultId == 0` clears default routing.

**Notes:**
- security: Restricted to `GOVERNANCE_ROLE`.

- validation: Non-zero ids must be active and have a configured adapter.

- state-changes: Updates `defaultStakingVaultId`.

- events: Emits `DefaultStakingVaultUpdated`.

- errors: Reverts with `InvalidVault`/`ZeroAddress` for invalid non-zero ids.

- reentrancy: No reentrancy-sensitive external calls.

- access: Governance-only.

- oracle: No oracle dependencies.


```solidity
function setDefaultStakingVaultId(uint256 vaultId) external onlyRole(GOVERNANCE_ROLE);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`vaultId`|`uint256`|New default vault id (or 0 to clear).|


### setRedemptionPriority

Sets ordered vault ids used when sourcing redemption liquidity from external vaults.

Replaces the full priority array with provided values.

**Notes:**
- security: Restricted to `GOVERNANCE_ROLE`.

- validation: Each id must be non-zero, active, and mapped to a configured adapter.

- state-changes: Replaces `redemptionPriorityVaultIds`.

- events: Emits `RedemptionPriorityUpdated`.

- errors: Reverts with `InvalidVault`/`ZeroAddress` on invalid entries.

- reentrancy: No reentrancy-sensitive external calls.

- access: Governance-only.

- oracle: No oracle dependencies.


```solidity
function setRedemptionPriority(uint256[] calldata vaultIds) external onlyRole(GOVERNANCE_ROLE);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`vaultIds`|`uint256[]`|Ordered vault ids to use for redemption withdrawals.|


### selfRegisterStQEURO

Registers this vault in stQEUROFactory using strict self-call semantics.

Previews deterministic token address, binds local state, then executes factory registration and verifies match.

**Notes:**
- security: Restricted to governance and protected by `nonReentrant`.

- validation: Requires non-zero factory address, non-zero vault id, and uninitialized local stQEURO state.

- state-changes: Sets `stQEUROFactory`, `stQEUROToken`, and `stQEUROVaultId` for this vault.

- events: Emits `StQEURORegistered` after successful factory registration.

- errors: Reverts on invalid inputs, duplicate initialization, or mismatched preview/registered token address.

- reentrancy: Guarded by `nonReentrant`; state binding follows CEI before external registration call.

- access: Restricted to `GOVERNANCE_ROLE`.

- oracle: No oracle dependencies.


```solidity
function selfRegisterStQEURO(address factory, uint256 vaultId, string calldata vaultName)
    external
    onlyRole(GOVERNANCE_ROLE)
    nonReentrant
    returns (address token);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`factory`|`address`|Address of stQEUROFactory.|
|`vaultId`|`uint256`|Desired vault id in the factory registry.|
|`vaultName`|`string`|Uppercase alphanumeric vault name.|

**Returns**

|Name|Type|Description|
|----|----|-----------|
|`token`|`address`|Newly deployed stQEURO token address.|


### creditVaultYield

Credits harvested user yield into a specific stQEURO vault as real QEURO backing.

Converts harvested user-side USDC into newly minted QEURO sent directly to the target stQEURO vault.
No protocol yield fee applies; configured execution costs are paid from the yield.

**Notes:**
- security: Restricted to `YIELD_DISTRIBUTOR_ROLE`; validates oracle, collateralization, and vault bindings.

- validation: Reverts on zero amounts, invalid vault ids, invalid prices, or unsafe collateralization.

- state-changes: Updates price cache metadata, protocol USDC/QEURO accounting, and hedger synchronization state.

- events: Emits no direct event; downstream token mint/transfer events provide observability.

- errors: Reverts on invalid inputs, failed transfers, unsafe mint conditions, or hedger sync failure.

- reentrancy: Guarded by `nonReentrant`.

- access: Restricted to addresses with `YIELD_DISTRIBUTOR_ROLE`.

- oracle: Requires validated EUR/USD and fresh execution depth/capacity when pricing is enabled.


```solidity
function creditVaultYield(uint256 vaultId, uint256 usdcAmount)
    external
    nonReentrant
    whenNotPaused
    onlyRole(YIELD_DISTRIBUTOR_ROLE)
    returns (uint256 qeuroMinted);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`vaultId`|`uint256`|Vault identifier whose stQEURO series receives the compounded yield.|
|`usdcAmount`|`uint256`|Amount of harvested USDC allocated to users for this vault.|

**Returns**

|Name|Type|Description|
|----|----|-----------|
|`qeuroMinted`|`uint256`|Net QEURO minted into the stQEURO vault.|


### _creditVaultYield

Credits already-held USDC into an stQEURO vault as freshly minted QEURO backing.

Shared core used by `creditVaultYield` (after pulling USDC from the caller) and by
`harvestAndDistributeVaultYield` (after realizing adapter yield into this contract).
Assumes `usdcAmount` USDC is already held by this contract; performs no transfer-in.
Reserves execution exposure before minting and excludes execution costs from reference backing.

**Notes:**
- security: Caller must enforce access control, pause, and reentrancy guards.

- validation: Reverts on invalid vault ids, empty share supply, invalid prices, or unsafe collateralization.

- state-changes: Updates price cache, totalUsdcHeld, totalMinted, hedger sync, and mints QEURO to the stQEURO vault.

- events: Emits no direct event; downstream token mint/transfer events provide observability.

- errors: Reverts on invalid inputs, failed transfers, unsafe mint conditions, or hedger sync failure.

- reentrancy: Must be invoked from a `nonReentrant` external entrypoint.

- access: Internal.

- oracle: Requires validated EUR/USD and fresh execution depth/capacity when pricing is enabled.


```solidity
function _creditVaultYield(uint256 vaultId, uint256 usdcAmount) internal returns (uint256 qeuroMinted);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`vaultId`|`uint256`|Vault identifier whose stQEURO series receives the compounded yield.|
|`usdcAmount`|`uint256`|Amount of already-held USDC to convert into stQEURO backing.|

**Returns**

|Name|Type|Description|
|----|----|-----------|
|`qeuroMinted`|`uint256`|Net QEURO minted into the stQEURO vault.|


### setFundingRateAnnualBps

Retired annual-funding setter retained for selector compatibility.

Always reverts; use setHedgerStakingYieldHaircutBps for the new percentage-of-yield policy.

**Notes:**
- security: Existing governance restriction remains.

- validation: This setting is no longer supported.

- state-changes: None.

- events: None.

- errors: InvalidCondition or access-control failure.

- reentrancy: No external calls.

- access: GOVERNANCE_ROLE.

- oracle: None.


```solidity
function setFundingRateAnnualBps(uint256 newRateBps) external view onlyRole(GOVERNANCE_ROLE);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`newRateBps`|`uint256`|Unused legacy annual funding input.|


### setHedgerYieldRecipient

Sets the recipient of the staking yield haircut.

Nonzero hedger payouts require this recipient to be configured.

**Notes:**
- security: Restricted to `GOVERNANCE_ROLE`.

- validation: Reverts on the zero address.

- state-changes: Updates `hedgerYieldRecipient`.

- events: Emits `HedgerYieldRecipientUpdated`.

- errors: Reverts with `ZeroAddress` for an invalid recipient.

- reentrancy: No reentrancy-sensitive external calls.

- access: Governance-only.

- oracle: No oracle dependencies.


```solidity
function setHedgerYieldRecipient(address newRecipient) external onlyRole(GOVERNANCE_ROLE);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`newRecipient`|`address`|New hedger yield recipient address.|


### harvestAndDistributeVaultYield

Harvests yield and allocates it by the staking ratio, with a haircut on gross staking yield.

The linked library snapshots ownership, realizes yield, routes USDC and records the keeper
timestamp. The existing credit path converts the post-haircut staker allocation into QEURO.
Allocation, execution admission and minting are one atomic operation.

**Notes:**
- security: Restricted to `YIELD_DISTRIBUTOR_ROLE`; protected by `nonReentrant` and pause.

- validation: Reverts when vault id is invalid/inactive or adapter is unset.

- state-changes: Updates the keeper harvest timestamp, protocol USDC/QEURO accounting, and stQEURO backing; moves USDC to the hedger recipient and treasury.

- events: Emits `VaultYieldDistributed`.

- errors: Reverts on invalid configuration, adapter failures, or unsafe credit conditions.

- reentrancy: Guarded by `nonReentrant`.

- access: Restricted to `YIELD_DISTRIBUTOR_ROLE`.

- oracle: Requires a fresh validated EUR/USD reference price.


```solidity
function harvestAndDistributeVaultYield(uint256 vaultId)
    external
    nonReentrant
    whenNotPaused
    onlyRole(YIELD_DISTRIBUTOR_ROLE);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`vaultId`|`uint256`|Vault id whose adapter yield is harvested and distributed.|


### previewVaultYieldDistribution

Preview USDC distribution using the harvest-time staking ratio; call with eth_call.

Non-view for ABI compatibility. No USDC is transferred.

**Notes:**
- security: Uses the same calculation and guards as harvest.

- validation: Active single funded strategy required. Conversion checks are separate.

- state-changes: None.

- events: None.

- errors: Propagates library validation errors.

- reentrancy: nonReentrant.

- access: Public.

- oracle: Fresh validated EUR/USD price.


```solidity
function previewVaultYieldDistribution(uint256 vaultId)
    external
    nonReentrant
    returns (StakingYieldLibrary.Split memory split);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`vaultId`|`uint256`|Selected strategy.|

**Returns**

|Name|Type|Description|
|----|----|-----------|
|`split`|`StakingYieldLibrary.Split`|Estimated allocations before execution costs.|


### setHedgerStakingYieldHaircutBps

Configure the hedger percentage of gross earned staking yield (0 to 100%).

The only configurable deduction from harvested staking yield; never deducts principal.

**Notes:**
- security: Governance only.

- validation: At most 10,000 bps.

- state-changes: Updates haircut setting.

- events: HedgerStakingYieldHaircutUpdated.

- errors: AboveLimit or access-control failure.

- reentrancy: No external calls.

- access: GOVERNANCE_ROLE.

- oracle: None.


```solidity
function setHedgerStakingYieldHaircutBps(uint256 newBps) external onlyRole(GOVERNANCE_ROLE);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`newBps`|`uint256`|Basis points, where 200 means 2% of earned yield.|


### yieldDistributionConfig

Read staking-yield distribution settings and the keeper's last-harvest timestamp.

Available from version 1.4.0; the retired annual funding rate is not returned here.

**Notes:**
- security: Read-only.

- validation: None.

- state-changes: None.

- events: None.

- errors: None.

- reentrancy: View only.

- access: Public.

- oracle: None.


```solidity
function yieldDistributionConfig(uint256 vaultId)
    external
    view
    returns (uint256 haircutBps, address hedgerRecipient, uint256 lastHarvest);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`vaultId`|`uint256`|Strategy identifier.|

**Returns**

|Name|Type|Description|
|----|----|-----------|
|`haircutBps`|`uint256`|Percentage of earned staking yield in basis points.|
|`hedgerRecipient`|`address`|Configured USDC recipient.|
|`lastHarvest`|`uint256`|Last successful harvest timestamp.|


### harvestConfig

Returns the yield-distribution configuration for a vault id.

Single read replacing the per-field getters to keep the contract under the EIP-170 limit.

**Notes:**
- security: Read-only helper.

- validation: No input validation required.

- state-changes: None.

- events: None.

- errors: None.

- reentrancy: Not applicable - view function.

- access: Public view.

- oracle: No oracle dependencies.


```solidity
function harvestConfig(uint256 vaultId)
    external
    view
    returns (uint256 fundingRateBps, address hedgerRecipient, uint256 lastHarvest);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`vaultId`|`uint256`|Vault id to query.|

**Returns**

|Name|Type|Description|
|----|----|-----------|
|`fundingRateBps`|`uint256`|Always zero: annual funding is retired.|
|`hedgerRecipient`|`address`|Configured hedger recipient; zero is not a treasury fallback.|
|`lastHarvest`|`uint256`|Timestamp of the last harvest+distribute for the vault id.|


### deployUsdcToVault

Deploys held USDC principal into a configured external vault adapter.

Operator flow for moving idle vault USDC into yield-bearing adapters.

**Notes:**
- security: Restricted to `VAULT_OPERATOR_ROLE`; protected by `nonReentrant`.

- validation: Reverts on zero amount, insufficient held liquidity, invalid vault id, or unset adapter.

- state-changes: Decreases `totalUsdcHeld`, increases per-vault and global external principal trackers.

- events: Emits `UsdcDeployedToExternalVault`.

- errors: Reverts on invalid inputs, accounting constraints, or adapter failures.

- reentrancy: Guarded by `nonReentrant`.

- access: Vault-operator role.

- oracle: No direct oracle dependency.


```solidity
function deployUsdcToVault(uint256 vaultId, uint256 usdcAmount)
    external
    nonReentrant
    onlyRole(VAULT_OPERATOR_ROLE);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`vaultId`|`uint256`|Target vault id.|
|`usdcAmount`|`uint256`|USDC amount to deploy (6 decimals).|


### getVaultExposure

Returns current exposure snapshot for a vault id.

Provides adapter address, active flag, tracked principal, and the adapter underlying read.

**Notes:**
- security: Read-only helper.

- validation: No additional validation; unknown ids return zeroed/default values.

- state-changes: No state changes.

- events: No events emitted.

- errors: Propagates a reverting adapter `totalUnderlying()` read (fail-closed).

- reentrancy: Not applicable for view function.

- access: Public view.

- oracle: No oracle dependencies.


```solidity
function getVaultExposure(uint256 vaultId)
    external
    view
    returns (address adapter, bool active, uint256 principalTracked, uint256 currentUnderlying);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`vaultId`|`uint256`|Vault id to query.|

**Returns**

|Name|Type|Description|
|----|----|-----------|
|`adapter`|`address`|Adapter address mapped to vault id.|
|`active`|`bool`|Whether vault id is active.|
|`principalTracked`|`uint256`|Principal tracked locally for vault id.|
|`currentUnderlying`|`uint256`|Current underlying balance from the adapter (0 when no adapter set).|


### _withdrawUsdcFromExternalVaults

Withdraws requested USDC from external vault adapters following priority ordering.

Iterates resolved priority list until amount is fully satisfied or reverts on shortfall.

**Notes:**
- security: Internal liquidity-sourcing helper for guarded redeem flows.

- validation: Reverts with `InsufficientBalance` if aggregate withdrawals cannot satisfy request.

- state-changes: Updates per-vault and global principal trackers via delegated withdrawal helper.

- events: Emits per-vault withdrawal events from delegated helper.

- errors: Reverts on insufficient liquidity or adapter withdrawal mismatch.

- reentrancy: Internal helper; downstream adapter calls are performed in controlled flow.

- access: Internal helper.

- oracle: No oracle dependencies.


```solidity
function _withdrawUsdcFromExternalVaults(uint256 usdcAmount) internal returns (uint256 usdcWithdrawn);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`usdcAmount`|`uint256`|Total USDC amount to source from external vaults.|

**Returns**

|Name|Type|Description|
|----|----|-----------|
|`usdcWithdrawn`|`uint256`|Total USDC withdrawn from adapters.|


### _resolveWithdrawalPriority

Resolves external-vault withdrawal priority list.

Uses explicit `redemptionPriorityVaultIds` when configured, otherwise falls back to default vault id.

**Notes:**
- security: Internal read helper.

- validation: Reverts if neither explicit priority nor default vault is available.

- state-changes: No state changes.

- events: No events emitted.

- errors: Reverts with `InsufficientBalance` when no usable routing exists.

- reentrancy: Not applicable for view helper.

- access: Internal helper.

- oracle: No oracle dependencies.


```solidity
function _resolveWithdrawalPriority() internal view returns (uint256[] memory priority);
```
**Returns**

|Name|Type|Description|
|----|----|-----------|
|`priority`|`uint256[]`|Ordered vault ids to use for withdrawal sourcing.|


### withdrawProtocolFees

Withdraws accumulated protocol fees

Fees accumulate during minting and redemptions

**Notes:**
- security: Validates input parameters and enforces security checks

- validation: Validates input parameters and business logic constraints

- state-changes: Updates contract state variables

- events: Emits relevant events for state changes

- errors: Throws custom errors for invalid conditions

- reentrancy: Not protected by a reentrancy guard

- access: Restricted to authorized roles

- oracle: Not applicable - no oracle dependency


```solidity
function withdrawProtocolFees(address to) external onlyRole(GOVERNANCE_ROLE);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`to`|`address`|Destination address for the fees|


### addHedgerDeposit

Adds hedger USDC deposit to vault's total USDC reserves

Called by HedgerPool when hedgers open positions to unify USDC liquidity

**Notes:**
- security: Validates caller is HedgerPool contract and amount is positive

- validation: Validates amount > 0 and caller is authorized HedgerPool

- state-changes: Updates totalUsdcHeld with hedger deposit amount

- events: Emits HedgerDepositAdded with deposit details

- errors: Throws "Vault: Only HedgerPool can call" if caller is not HedgerPool

- errors: Throws "Vault: Amount must be positive" if amount is zero

- reentrancy: Protected by nonReentrant modifier

- access: Restricted to HedgerPool contract only

- oracle: No oracle dependencies


```solidity
function addHedgerDeposit(uint256 usdcAmount) external nonReentrant;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`usdcAmount`|`uint256`|Amount of USDC deposited by hedger (6 decimals)|


### withdrawHedgerDeposit

Withdraws hedger USDC deposit from vault's reserves

Called by HedgerPool when hedgers close positions to return their deposits

**Notes:**
- security: Validates caller is HedgerPool, amount is positive, and sufficient reserves

- validation: Validates amount > 0, caller is authorized, and totalUsdcHeld >= amount

- state-changes: Updates totalUsdcHeld and transfers USDC to hedger

- events: Emits HedgerDepositWithdrawn with withdrawal details

- errors: Throws "Vault: Only HedgerPool can call" if caller is not HedgerPool

- errors: Throws "Vault: Amount must be positive" if amount is zero

- errors: Throws "Vault: Insufficient USDC reserves" if not enough USDC available

- reentrancy: Protected by nonReentrant modifier

- access: Restricted to HedgerPool contract only

- oracle: No oracle dependencies


```solidity
function withdrawHedgerDeposit(address hedger, uint256 usdcAmount) external nonReentrant;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`hedger`|`address`|Address of the hedger receiving the USDC|
|`usdcAmount`|`uint256`|Amount of USDC to withdraw (6 decimals)|


### getTotalUsdcAvailable

Gets the total USDC available (vault + Aave)

Returns total USDC that can be used for withdrawals/redemptions

**Notes:**
- security: No security validations required - view function

- validation: No input validation required - view function

- state-changes: No state changes - view function only

- events: No events emitted

- errors: No errors thrown

- reentrancy: Not applicable - view function

- access: Public access - anyone can query total USDC available

- oracle: No oracle dependencies


```solidity
function getTotalUsdcAvailable() external view returns (uint256);
```
**Returns**

|Name|Type|Description|
|----|----|-----------|
|`<none>`|`uint256`|uint256 Total USDC available (vault + Aave) (6 decimals)|


### updatePriceCache

Refreshes the deviation-baseline price cache to the current valid oracle price

PERMISSIONLESS. The cache baseline only ever advances to a price the oracle itself
reports as valid (this reverts on `!isValid`), so anyone (e.g. a keeper) can re-baseline
during a sharp EUR move to clear the vault's 2% deviation guard and restore mint/redeem
availability without waiting on a governance multisig. It cannot commit a manipulated or
stale price — the oracle's own bounds / staleness / circuit-breaker checks gate validity.
Tradeoff: this removes the governance-in-the-loop pause on the vault's SECONDARY deviation
circuit; the oracle adapter's validity remains the primary protection layer.

**Notes:**
- security: Permissionless; only commits an oracle-validated price; nonReentrant.

- validation: Validates oracle price is valid before updating cache

- state-changes: Updates lastValidEurUsdPrice, lastPriceUpdateBlock, and lastPriceUpdateTime

- events: Emits PriceCacheUpdated event

- errors: Reverts if oracle price is invalid

- reentrancy: Protected by nonReentrant

- access: Public - callable by anyone

- oracle: Requires valid oracle price


```solidity
function updatePriceCache() external nonReentrant;
```

### _applyPriceCacheUpdate

Applies a validated price cache update

Commit-phase helper called via explicit self-call from `updatePriceCache`.

**Notes:**
- security: Restricted by `onlySelf`

- validation: Assumes caller already validated oracle output

- state-changes: Updates `lastValidEurUsdPrice`, `lastPriceUpdateBlock`, and `lastPriceUpdateTime`

- events: Emits `PriceCacheUpdated`

- errors: None

- reentrancy: No external calls

- access: External self-call entrypoint only

- oracle: No direct oracle reads (uses pre-validated input)


```solidity
function _applyPriceCacheUpdate(uint256 oldPrice, uint256 eurUsdPrice) external onlySelf;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`oldPrice`|`uint256`|Previous cached EUR/USD price|
|`eurUsdPrice`|`uint256`|New validated EUR/USD price|


### _commitPriceCache

Commits the validated EUR/USD price-cache fields used for flash-loan/deviation protection.

Consolidates the repeated cache-write pattern shared by the mint, redeem, liquidation, and
yield-crediting commit paths plus the governance cache setters. Refreshes the timestamp only
when the supplied price is valid (commit/governance callers pass `true` for already-validated
prices). Replaces the former `_updatePriceTimestamp` helper.

**Notes:**
- security: Writes only price-cache bookkeeping fields; callers enforce price validation.

- validation: Assumes the caller already validated the supplied price.

- state-changes: Updates lastPriceUpdateBlock, lastValidEurUsdPrice, and (if valid) lastPriceUpdateTime.

- events: No events emitted.

- errors: No errors thrown.

- reentrancy: Not protected - internal function only.

- access: Internal function - no access restrictions.

- oracle: No oracle dependencies.


```solidity
function _commitPriceCache(uint256 eurUsdPrice, bool isValidPrice) internal;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`eurUsdPrice`|`uint256`|Validated EUR/USD price to cache (18 decimals).|
|`isValidPrice`|`bool`|Whether the price is valid; when true, refreshes `lastPriceUpdateTime`.|


### _getExternalVaultCollateralBalance

Computes aggregate external-vault collateral, valued loss-aware per position.

Sums `min(principalUsdcByVaultId[id], adapter.totalUnderlying())` over the redemption
set (see `_externalVaultCollateral`). Fails closed on an adapter read failure.

**Notes:**
- security: Internal read helper; performs staticcalls to configured adapters.

- validation: Per-position value is capped at the live adapter underlying.

- state-changes: No state changes.

- events: No events emitted.

- errors: Propagates a reverting adapter `totalUnderlying()` read (fail-closed).

- reentrancy: Not applicable for view helper.

- access: Internal helper.

- oracle: No oracle dependencies.


```solidity
function _getExternalVaultCollateralBalance() internal view returns (uint256 externalCollateral);
```
**Returns**

|Name|Type|Description|
|----|----|-----------|
|`externalCollateral`|`uint256`|Total external collateral balance in USDC units.|


### _externalVaultCollateral

Loss-aware USDC value of one external vault position: min(principal, adapterUnderlying).

The principal cap keeps unharvested yield out of redemption backing; the underlying cap
reflects an ERC-4626 share-price loss immediately. Shares the adapter read with
`getVaultExposure` via `_adapterUnderlying`.

**Notes:**
- security: Read-only helper; performs a staticcall to the adapter.

- validation: Returns 0 for a zero-principal vault.

- state-changes: None.

- events: None.

- errors: Propagates a reverting adapter `totalUnderlying()` read (fail-closed).

- reentrancy: Not applicable for view helper.

- access: Internal helper.

- oracle: No oracle dependencies.


```solidity
function _externalVaultCollateral(uint256 vaultId) internal view returns (uint256 value);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`vaultId`|`uint256`|External staking vault id.|

**Returns**

|Name|Type|Description|
|----|----|-----------|
|`value`|`uint256`|Loss-aware collateral contribution for the vault id, in USDC (6 decimals).|


### _adapterUnderlying

Reads an adapter's live `totalUnderlying()`, or 0 when no adapter is configured.

Shared by `_externalVaultCollateral` (collateral accounting) and `getVaultExposure`
(reporting) so the adapter read exists once. Intentionally NOT wrapped in try/catch: a
failed read fails closed rather than masking a loss as intact principal. Standard
ERC-4626 adapters do not revert on this view.

**Notes:**
- security: Read-only helper; performs a staticcall to the adapter.

- validation: Returns 0 when the adapter is unset.

- state-changes: None.

- events: None.

- errors: Propagates a reverting adapter `totalUnderlying()` read (fail-closed).

- reentrancy: Not applicable for view helper.

- access: Internal helper.

- oracle: No oracle dependencies.


```solidity
function _adapterUnderlying(IExternalStakingVault adapter) internal view returns (uint256 underlying);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`adapter`|`IExternalStakingVault`|External staking vault adapter (may be the zero adapter).|

**Returns**

|Name|Type|Description|
|----|----|-----------|
|`underlying`|`uint256`|Adapter underlying USDC value, or 0 when the adapter is unset.|


### _isInRedemptionSet

Returns whether a vault id belongs to the redemption set used for collateral counting.

Mirrors EXACTLY the membership notion of `_getExternalVaultCollateralBalance` and
`_resolveWithdrawalPriority`: a vault is in the set iff it appears in
`redemptionPriorityVaultIds`, or (when that list is empty) it is the non-zero
`defaultStakingVaultId`. Deployment is gated on this so principal can only ever land in
a vault that is both counted as collateral and reachable by the withdrawal path.

**Notes:**
- security: Internal read helper.

- validation: No input validation.

- state-changes: None.

- events: None.

- errors: None.

- reentrancy: Not applicable for view helper.

- access: Internal helper.

- oracle: No oracle dependencies.


```solidity
function _isInRedemptionSet(uint256 vaultId) internal view returns (bool inSet);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`vaultId`|`uint256`|Vault id to test.|

**Returns**

|Name|Type|Description|
|----|----|-----------|
|`inSet`|`bool`|True when the vault id is counted/withdrawable.|


### _requireInRedemptionSet

Reverts unless the vault id is in the redemption set (counted + withdrawable).

Used to gate external-vault deployment so collateral counting, withdrawal capacity, and
deployed principal stay in lockstep. A vault that is active but absent from
the redemption priority/default set would otherwise hold principal that is excluded from
collateral and unreachable by the withdrawal path, stranding funds in liquidation.

**Notes:**
- security: Internal guard.

- validation: Reverts with `InvalidVault` when the vault id is outside the redemption set.

- state-changes: None.

- events: None.

- errors: Reverts with `CommonErrorLibrary.InvalidVault`.

- reentrancy: Not applicable for view helper.

- access: Internal helper.

- oracle: No oracle dependencies.


```solidity
function _requireInRedemptionSet(uint256 vaultId) internal view;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`vaultId`|`uint256`|Vault id being deployed to.|


### _getTotalCollateralWithAccruedYield

Returns total principal-backed collateral (held USDC + tracked external principal).

Sum of `totalUsdcHeld` and `_getExternalVaultCollateralBalance()`. Despite the legacy
name, this intentionally EXCLUDES unharvested external-vault yield: the
value equals what redemption/withdrawal can actually source, so collateral counting and
withdrawal capacity stay consistent. Harvested yield is routed to stQEURO holders.

**Notes:**
- security: Internal read helper.

- validation: No input validation required.

- state-changes: No state changes.

- events: No events emitted.

- errors: Propagates unexpected view-read errors.

- reentrancy: Not applicable for view helper.

- access: Internal helper.

- oracle: No direct oracle dependency.


```solidity
function _getTotalCollateralWithAccruedYield() internal view returns (uint256);
```
**Returns**

|Name|Type|Description|
|----|----|-----------|
|`<none>`|`uint256`|Total collateral in USDC units.|


### _routeProtocolFees

Routes protocol fees between HedgerPool reserve and FeeCollector at source.

Splits fee flow using `hedgerRewardFeeSplit` and transfers shares to each destination.

**Notes:**
- security: Validates required dependency addresses before routing each share.

- validation: No-op when `fee == 0`; reverts on unset required destinations.

- state-changes: Increases allowances and forwards fee shares to HedgerPool/FeeCollector.

- events: Emits `ProtocolFeeRouted`.

- errors: Reverts when HedgerPool/FeeCollector dependencies are unset for non-zero shares.

- reentrancy: Internal function; external calls are to configured protocol dependencies.

- access: Internal helper.

- oracle: No oracle interaction.


```solidity
function _routeProtocolFees(uint256 fee, string memory sourceType) internal;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`fee`|`uint256`|Total fee amount in USDC (6 decimals).|
|`sourceType`|`string`|Source tag passed through to FeeCollector accounting.|


### getProtocolCollateralizationRatio

Calculates the current protocol collateralization ratio.

Formula: `CR = (TotalCollateral / BackingRequirement) * 1e20`
Where:
- `TotalCollateral = totalUsdcHeld + currentAaveCollateral` (includes accrued Aave yield when available)
- `BackingRequirement = QEUROSupply * cachedEurUsdPrice / 1e30` (USDC value of outstanding debt)
Returns ratio in 18-decimal percentage format:
- `100% = 1e20`
- `101% = 1.01e20`

**Notes:**
- security: View function using cached price and current collateral state

- validation: Returns 0 if pools are unset, supply is 0, or price cache is uninitialized

- state-changes: None

- events: None

- errors: None

- reentrancy: Not applicable - view function

- access: Public - anyone can check collateralization ratio

- oracle: Uses cached oracle price (`lastValidEurUsdPrice`)


```solidity
function getProtocolCollateralizationRatio() public view returns (uint256 ratio);
```
**Returns**

|Name|Type|Description|
|----|----|-----------|
|`ratio`|`uint256`|Current collateralization ratio in 18-decimal percentage format|


### _getProtocolCollateralizationRatioAtPrice

Calculates protocol collateralization ratio using a supplied EUR/USD price.

Used by redemption routing so the liquidation decision and payout share one validated price.

**Notes:**
- security: Internal helper using caller-supplied validated oracle price.

- validation: Returns 0 if pools are unset, supply is 0, price is 0, or backing is 0.

- state-changes: None.

- events: None.

- errors: None.

- reentrancy: Not applicable - view function.

- access: Internal.

- oracle: Uses supplied oracle price.


```solidity
function _getProtocolCollateralizationRatioAtPrice(uint256 eurUsdPrice) internal view returns (uint256 ratio);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`eurUsdPrice`|`uint256`|EUR/USD price to value QEURO debt, in 18 decimals.|

**Returns**

|Name|Type|Description|
|----|----|-----------|
|`ratio`|`uint256`|Collateralization ratio in 18-decimal percentage format.|


### canMint

Checks if minting is allowed based on the CACHED collateralization ratio

ADVISORY / OBSERVABILITY ONLY. Evaluates the mint gate against the cached EUR/USD price
(`lastValidEurUsdPrice`), which can lag the live oracle price by up to the configured 2%
deviation guard. The BINDING mint decision is enforced inside the mint flow via
`_enforceMintEligibility(eurUsdPrice)` using the live oracle price, so off-chain callers
of this view may briefly disagree with whether a mint would actually succeed.

**Notes:**
- security: Validates input parameters and enforces security checks

- validation: Validates input parameters and business logic constraints

- state-changes: No state changes - view function

- events: No events emitted - view function

- errors: No errors thrown - safe view function

- reentrancy: Not applicable - view function

- access: Public - anyone can check minting status

- oracle: Uses cached oracle price (`lastValidEurUsdPrice`)


```solidity
function canMint() public view returns (bool);
```
**Returns**

|Name|Type|Description|
|----|----|-----------|
|`<none>`|`bool`|canMint Whether minting is currently allowed at the cached price|


### _canMintAtPrice

Evaluates mint eligibility using a supplied EUR/USD price.

Shared by the cached `canMint()` view and the live-price binding gate
`_enforceMintEligibility`. The `lastValidEurUsdPrice == 0` guard enforces the
invariant that the price cache is bootstrapped before any mint, independent
of which price values the collateralization ratio.

**Notes:**
- security: Internal helper using caller-supplied price.

- validation: Requires bootstrapped cache, active hedger, and either dust-only supply or CR >= mint threshold.

- state-changes: None.

- events: None.

- errors: None - returns boolean flag.

- reentrancy: Not applicable - view function.

- access: Internal.

- oracle: Uses supplied oracle price.


```solidity
function _canMintAtPrice(uint256 eurUsdPrice) internal view returns (bool allowed);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`eurUsdPrice`|`uint256`|EUR/USD price used to value QEURO debt for the CR check (18 decimals).|

**Returns**

|Name|Type|Description|
|----|----|-----------|
|`allowed`|`bool`|Whether minting is permitted at the supplied price.|


### initializePriceCache

Pure view variant of getProtocolCollateralizationRatio using cached oracle price.

Seeds the oracle price cache so minting checks have a baseline.

Delegates to `getProtocolCollateralizationRatio()` and performs no state refresh.

Governance MUST call this once immediately after deployment, before any user mints.
Uses an explicit bootstrap price to avoid external oracle interaction in this state-changing call.

**Notes:**
- security: View-only wrapper.

- validation: Inherits validation/fallback behavior from delegated function.

- state-changes: None - view function.

- events: None.

- errors: None.

- reentrancy: Not applicable - view function.

- access: Public.

- oracle: Uses cached oracle price.

- security: Restricted to governance.

- validation: Requires `initialEurUsdPrice > 0`.

- state-changes: Sets `lastValidEurUsdPrice`, `lastPriceUpdateBlock`, and `lastPriceUpdateTime`.

- events: Emits `PriceCacheUpdated`.

- errors: Reverts when price is zero or cache is already initialized.

- reentrancy: Not applicable - no external callbacks.

- access: Restricted to `GOVERNANCE_ROLE`.

- oracle: Bootstrap input should come from governance/oracle process.


```solidity
function initializePriceCache(uint256 initialEurUsdPrice) external onlyRole(GOVERNANCE_ROLE);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`initialEurUsdPrice`|`uint256`|Initial EUR/USD price in 18 decimals.|


### shouldTriggerLiquidation

Checks if liquidation should be triggered based on the CACHED collateralization ratio

ADVISORY / OBSERVABILITY ONLY. Evaluates against the cached EUR/USD price
(`lastValidEurUsdPrice`), which can lag the live oracle price by up to the configured 2%
deviation guard, so this may briefly disagree with live redemption routing near the
threshold. The authoritative liquidation decision is made inside `redeemQEURO` using the
live oracle price; for an authoritative live check use `shouldTriggerLiquidationLive()`.
Mirrors `redeemQEURO` routing semantics: true only when `0 < CR <= criticalCollateralizationRatio`
(a zero ratio means uninitialized/empty protocol, which is not a liquidation state).

**Notes:**
- security: View function - no state changes

- validation: No input validation required - safe view function

- state-changes: No state changes - view function

- events: No events emitted - view function

- errors: No errors thrown - safe view function

- reentrancy: Not applicable - view function

- access: Public - anyone can check liquidation status

- oracle: Uses cached oracle price (`lastValidEurUsdPrice`)


```solidity
function shouldTriggerLiquidation() public view returns (bool shouldLiquidate);
```
**Returns**

|Name|Type|Description|
|----|----|-----------|
|`shouldLiquidate`|`bool`|Whether liquidation should be triggered at the cached price|


### shouldTriggerLiquidationLive

Authoritative live-price check for whether the protocol is in liquidation territory.

Reads the live EUR/USD price from the oracle and applies the same routing decision used by
`redeemQEURO` (`0 < CR <= criticalCollateralizationRatio`). Non-`view` because the oracle
EUR/USD getter is non-`view` at the `IOracle` interface level; off-chain consumers should
call via `eth_call`/`staticCall` (no protocol state is mutated by this function).

**Notes:**
- security: Read-only intent; performs no protocol state changes.

- validation: Reverts if the oracle EUR/USD price is invalid.

- state-changes: None in this contract.

- events: No events emitted.

- errors: Reverts with `InvalidOraclePrice` when the oracle price is invalid.

- reentrancy: No protocol state changes; single external oracle read.

- access: Public - anyone can check live liquidation status.

- oracle: Requires a fresh, valid live EUR/USD oracle price.


```solidity
function shouldTriggerLiquidationLive() external returns (bool shouldLiquidate, uint256 collateralizationRatio);
```
**Returns**

|Name|Type|Description|
|----|----|-----------|
|`shouldLiquidate`|`bool`|True if the protocol is at/below the critical ratio at the live price.|
|`collateralizationRatio`|`uint256`|Current collateralization ratio in 18-decimal percentage format (1e20 = 100%).|


### pause

Pauses all vault operations

When paused:
- No mint/redeem possible
- Read functions still active

**Notes:**
- security: Validates input parameters and enforces security checks

- validation: Validates input parameters and business logic constraints

- state-changes: Updates contract state variables

- events: Emits relevant events for state changes

- errors: Throws custom errors for invalid conditions

- reentrancy: Not protected by a reentrancy guard

- access: Restricted to authorized roles

- oracle: Not applicable - no oracle dependency


```solidity
function pause() external onlyRole(EMERGENCY_ROLE);
```

### unpause

Unpauses and resumes operations

Resumes all vault operations after emergency pause

**Notes:**
- security: Validates input parameters and enforces security checks

- validation: Validates input parameters and business logic constraints

- state-changes: Updates contract state variables

- events: Emits relevant events for state changes

- errors: Throws custom errors for invalid conditions

- reentrancy: Not protected by a reentrancy guard

- access: Restricted to authorized roles

- oracle: Not applicable - no oracle dependency


```solidity
function unpause() external onlyRole(EMERGENCY_ROLE);
```

### recoverToken

Recovers tokens accidentally sent to the vault to treasury only

Protections:
- Cannot recover own vault tokens
- Tokens are sent to treasury address only
- Only third-party tokens can be recovered

**Notes:**
- security: Validates input parameters and enforces security checks

- validation: Validates input parameters and business logic constraints

- state-changes: Updates contract state variables

- events: Emits relevant events for state changes

- errors: Throws custom errors for invalid conditions

- reentrancy: Not protected by a reentrancy guard

- access: Restricted to DEFAULT_ADMIN_ROLE

- oracle: No oracle dependencies


```solidity
function recoverToken(address token, uint256 amount) external onlyRole(DEFAULT_ADMIN_ROLE);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`token`|`address`|Token contract address|
|`amount`|`uint256`|Amount to recover|


### recoverETH

Recover ETH to treasury address only

SECURITY: Restricted to treasury to prevent arbitrary ETH transfers

Security considerations:
- Only DEFAULT_ADMIN_ROLE can recover
- Prevents sending to zero address
- Validates balance before attempting transfer
- Uses call() for reliable ETH transfers to any contract

**Notes:**
- security: Validates input parameters and enforces security checks

- validation: Validates input parameters and business logic constraints

- state-changes: Updates contract state variables

- events: Emits relevant events for state changes

- errors: Throws custom errors for invalid conditions

- reentrancy: Not protected by a reentrancy guard

- access: Restricted to authorized roles

- oracle: Not applicable - no oracle dependency


```solidity
function recoverETH() external onlyRole(DEFAULT_ADMIN_ROLE);
```

### _syncMintWithHedgersOrRevert

Internal helper to notify HedgerPool about user mints.

Mint path must fail if hedger synchronization fails.

**Notes:**
- security: Internal hard-fail synchronization helper.

- validation: No-op on zero amount; otherwise requires downstream HedgerPool success.

- state-changes: No direct state changes in vault; delegates accounting updates to HedgerPool.

- events: None in vault.

- errors: Propagates HedgerPool reverts to preserve atomicity.

- reentrancy: Not applicable - internal helper.

- access: Internal helper.

- oracle: Uses provided cached/fetched fill price from caller context.


```solidity
function _syncMintWithHedgersOrRevert(uint256 amount, uint256 fillPrice, uint256 qeuroAmount) internal;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`amount`|`uint256`|Gross USDC amount allocated to hedger fills (6 decimals).|
|`fillPrice`|`uint256`|EUR/USD price used for fill accounting (18 decimals).|
|`qeuroAmount`|`uint256`|QEURO minted amount to track against hedger exposure (18 decimals).|


### _syncRedeemWithHedgers

Internal helper to notify HedgerPool about user redeems

Releases hedger fills atomically. Reverts propagate, so a paused or
otherwise unavailable HedgerPool blocks the redeem instead of desyncing exposure.

**Notes:**
- security: Internal helper; relies on HedgerPool access control

- validation: No additional validation beyond non-zero guard

- state-changes: None inside the vault; delegates to HedgerPool

- events: None

- errors: Propagates HedgerPool reverts to preserve redeem/hedger atomicity

- reentrancy: Not applicable

- access: Internal helper

- oracle: Not applicable


```solidity
function _syncRedeemWithHedgers(uint256 amount, uint256 redeemPrice, uint256 qeuroAmount) internal;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`amount`|`uint256`|Gross USDC returned to the user (6 decimals)|
|`redeemPrice`|`uint256`|EUR/USD oracle price used for the redeem (18 decimals)|
|`qeuroAmount`|`uint256`|QEURO amount that was redeemed (18 decimals)|


### executeWithQuote

Dispatch one signed operation with the original caller and existing accounting.

Invoked through the consumer; delegatecall retains its storage and original sender.

**Notes:**
- security: Consumer permissions and accounting checks remain in force.

- validation: Applies the selected operation's bounds; failures revert the entire call.

- state-changes: Updates the calling consumer and downstream contracts as described above.

- events: Underlying operation and token events when applicable.

- errors: Reverts on invalid inputs, permissions or failed downstream calls.

- reentrancy: The consuming operation retains its existing reentrancy guards.

- access: Consumer entrypoint permissions; this helper grants no additional authority.

- oracle: Uses the consumer's configured reference and execution paths where the operation requires pricing.


```solidity
function executeWithQuote(bytes calldata callData, bytes calldata authorization)
    external
    whenNotPaused
    returns (bytes memory result);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`callData`|`bytes`|Complete ABI-encoded operation, including route and output bounds.|
|`authorization`|`bytes`|ABI-encoded report or quote authorization required by this entrypoint.|

**Returns**

|Name|Type|Description|
|----|----|-----------|
|`result`|`bytes`|ABI-encoded return data of the dispatched operation.|


### preparePoolQuote

Begin an atomic pool route bound to its original user and complete calldata.

Invoked through the consumer; delegatecall retains its storage and original sender.

**Notes:**
- security: Consumer permissions and accounting checks remain in force.

- validation: Applies the selected operation's bounds; failures revert the entire call.

- state-changes: Updates the calling consumer and downstream contracts as described above.

- events: Underlying operation and token events when applicable.

- errors: Reverts on invalid inputs, permissions or failed downstream calls.

- reentrancy: The consuming operation retains its existing reentrancy guards.

- access: Consumer entrypoint permissions; this helper grants no additional authority.

- oracle: Uses the consumer's configured reference and execution paths where the operation requires pricing.


```solidity
function preparePoolQuote(address user, bytes calldata callData, bytes calldata authorization)
    external
    whenNotPaused;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`user`|`address`|Original payer whose nonce and settlement are bound.|
|`callData`|`bytes`|Complete ABI-encoded operation, including route and output bounds.|
|`authorization`|`bytes`|ABI-encoded report or quote authorization required by this entrypoint.|


### finishPoolQuote

Finish the atomic pool route after its conversion has been consumed.

Invoked through the consumer; delegatecall retains its storage and original sender.

**Notes:**
- security: Consumer permissions and accounting checks remain in force.

- validation: Applies the selected operation's bounds; failures revert the entire call.

- state-changes: Updates the calling consumer and downstream contracts as described above.

- events: Underlying operation and token events when applicable.

- errors: Reverts on invalid inputs, permissions or failed downstream calls.

- reentrancy: The consuming operation retains its existing reentrancy guards.

- access: Consumer entrypoint permissions; this helper grants no additional authority.

- oracle: Uses the consumer's configured reference and execution paths where the operation requires pricing.


```solidity
function finishPoolQuote() external;
```

### emergencyRedeemQEURO

Run the governed budgeted emergency redemption path.

Invoked through the consumer; delegatecall retains its storage and original sender.

**Notes:**
- security: Consumer permissions and accounting checks remain in force.

- validation: Applies the selected operation's bounds; failures revert the entire call.

- state-changes: Updates the calling consumer and downstream contracts as described above.

- events: Underlying operation and token events when applicable.

- errors: Reverts on invalid inputs, permissions or failed downstream calls.

- reentrancy: The consuming operation retains its existing reentrancy guards.

- access: Consumer entrypoint permissions; this helper grants no additional authority.

- oracle: Uses the consumer's configured reference and execution paths where the operation requires pricing.


```solidity
function emergencyRedeemQEURO(uint256 amount, uint256 minimum) external whenNotPaused;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`amount`|`uint256`|Amount in the token units of the selected operation.|
|`minimum`|`uint256`|Minimum acceptable output in the output token's raw units.|


### _executeSignedExtension

Forward only explicitly declared quote entrypoints to the statically linked extension.

The extension preserves msg.sender, validates mode/access, and delegates only signed selectors.


```solidity
function _executeSignedExtension() private;
```

### configureExecutionPricing

Configure the execution pricing module while settlement is paused.

Existing admission must be fully acknowledged before changing modules.

**Notes:**
- security: Governance only; cannot discard outstanding admission.

- validation: Requires paused vault, correct module binding and zero pending exposure.

- state-changes: Updates executionPricing.

- events: ExecutionPricingConfigured.

- errors: Propagates access, pause, binding or pending-exposure errors.

- reentrancy: Calls trusted read-only module checks.

- access: GOVERNANCE_ROLE while paused.

- oracle: No price read.


```solidity
function configureExecutionPricing(address module) external onlyRole(GOVERNANCE_ROLE) whenPaused;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`module`|`address`|Vault-bound module, or zero to deactivate after reconciliation.|


### proposeDevMode

Toggles dev mode to disable price caching requirements

Propose a dev-mode change; enforces a 48-hour timelock before it can be applied

DEV ONLY: When enabled, price deviation checks are skipped for testing

**Notes:**
- security: Only callable by DEFAULT_ADMIN_ROLE

- validation: No input validation required

- state-changes: Updates devModeEnabled flag

- events: Emits DevModeToggled event

- errors: No errors thrown

- reentrancy: Not protected - simple state change

- access: Restricted to DEFAULT_ADMIN_ROLE

- oracle: No oracle dependencies


```solidity
function proposeDevMode(bool enabled) external onlyRole(DEFAULT_ADMIN_ROLE);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`enabled`|`bool`|True to enable dev mode, false to disable|


### applyDevMode

Apply a previously proposed dev-mode change after the timelock has elapsed.

Finalizes the pending proposal created by `proposeDevMode`.

**Notes:**
- security: Restricted to default admin and time-locked via `DEV_MODE_DELAY`.

- validation: Requires active pending proposal and elapsed delay.

- state-changes: Updates `devModeEnabled` and clears `devModePendingAt`.

- events: Emits `DevModeToggled`.

- errors: Reverts when no proposal is pending or delay is not satisfied.

- reentrancy: Not applicable - simple state transition.

- access: Restricted to `DEFAULT_ADMIN_ROLE`.

- oracle: No oracle interaction.


```solidity
function applyDevMode() external onlyRole(DEFAULT_ADMIN_ROLE);
```

## Events
### QEUROminted
Emitted when QEURO is minted


```solidity
event QEUROminted(address indexed user, uint256 usdcAmount, uint256 qeuroAmount);
```

### QEURORedeemed
Emitted when QEURO is redeemed


```solidity
event QEURORedeemed(address indexed user, uint256 qeuroAmount, uint256 usdcAmount);
```

### LiquidationRedeemed
Emitted when QEURO is redeemed in liquidation mode (pro-rata)


```solidity
event LiquidationRedeemed(
    address indexed user, uint256 qeuroAmount, uint256 usdcPayout, uint256 collateralizationRatioBps, bool isPremium
);
```

**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`user`|`address`|Address of the user redeeming QEURO|
|`qeuroAmount`|`uint256`|Amount of QEURO redeemed (18 decimals)|
|`usdcPayout`|`uint256`|Amount of USDC received (6 decimals)|
|`collateralizationRatioBps`|`uint256`|Protocol CR at redemption time (basis points)|
|`isPremium`|`bool`|True if user received more than fair value (CR > 100%)|

### HedgerDepositAdded
Emitted when hedger deposits USDC to vault for unified liquidity


```solidity
event HedgerDepositAdded(address indexed hedgerPool, uint256 usdcAmount, uint256 totalUsdcHeld);
```

**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`hedgerPool`|`address`|Address of the HedgerPool contract that made the deposit|
|`usdcAmount`|`uint256`|Amount of USDC deposited (6 decimals)|
|`totalUsdcHeld`|`uint256`|New total USDC held in vault after deposit (6 decimals)|

### HedgerDepositWithdrawn
Emitted when hedger withdraws USDC from vault


```solidity
event HedgerDepositWithdrawn(address indexed hedger, uint256 usdcAmount, uint256 totalUsdcHeld);
```

**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`hedger`|`address`|Address of the hedger receiving the USDC|
|`usdcAmount`|`uint256`|Amount of USDC withdrawn (6 decimals)|
|`totalUsdcHeld`|`uint256`|New total USDC held in vault after withdrawal (6 decimals)|

### ParametersUpdated
Emitted when parameters are changed

OPTIMIZED: Indexed parameter type for efficient filtering


```solidity
event ParametersUpdated(string indexed parameterType, uint256 mintFee, uint256 redemptionFee);
```

### CollateralizationThresholdsUpdated
Emitted when price deviation protection is triggered

Emitted when collateralization thresholds are updated by governance

Helps monitor potential flash loan attacks


```solidity
event CollateralizationThresholdsUpdated(
    uint256 indexed minCollateralizationRatioForMinting,
    uint256 indexed criticalCollateralizationRatio,
    address indexed caller
);
```

**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`minCollateralizationRatioForMinting`|`uint256`|New minimum collateralization ratio for minting (in 18 decimals)|
|`criticalCollateralizationRatio`|`uint256`|New critical collateralization ratio for liquidation (in 18 decimals)|
|`caller`|`address`|Address of the governance role holder who updated the thresholds|

### PriceDeviationDetected

```solidity
event PriceDeviationDetected(
    uint256 currentPrice, uint256 lastValidPrice, uint256 deviationBps, uint256 blockNumber
);
```

### PriceCacheUpdated
Emitted when price cache is manually updated by governance


```solidity
event PriceCacheUpdated(uint256 oldPrice, uint256 newPrice, uint256 blockNumber);
```

**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`oldPrice`|`uint256`|Previous cached price|
|`newPrice`|`uint256`|New cached price|
|`blockNumber`|`uint256`|Block number when cache was updated|

### DevModeToggled
Emitted when dev mode is toggled


```solidity
event DevModeToggled(bool enabled, address indexed caller);
```

**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`enabled`|`bool`|Whether dev mode is enabled or disabled|
|`caller`|`address`|Address that triggered the toggle|

### DevModeProposed
Emitted when a dev-mode change is proposed


```solidity
event DevModeProposed(bool pending, uint256 activatesAt);
```

**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`pending`|`bool`|The proposed dev-mode value|
|`activatesAt`|`uint256`|Timestamp at which the change can be applied|

### StakingVaultConfigured
Emitted when an external staking vault adapter is configured.


```solidity
event StakingVaultConfigured(uint256 indexed vaultId, address indexed adapter, bool active);
```

### ExternalVaultLossRealized

```solidity
event ExternalVaultLossRealized(uint256 indexed vaultId, uint256 previousPrincipal, uint256 currentUnderlying);
```

### DefaultStakingVaultUpdated

```solidity
event DefaultStakingVaultUpdated(uint256 indexed previousVaultId, uint256 indexed newVaultId);
```

### RedemptionPriorityUpdated

```solidity
event RedemptionPriorityUpdated(uint256[] vaultIds);
```

### StQEURORegistered

```solidity
event StQEURORegistered(
    address indexed factory, uint256 indexed vaultId, address indexed stQEUROToken, string vaultName
);
```

### UsdcDeployedToExternalVault

```solidity
event UsdcDeployedToExternalVault(uint256 indexed vaultId, uint256 indexed usdcAmount, uint256 principalInVault);
```

### VaultYieldDistributed
Emitted when harvested external-vault yield is distributed across hedger/user/treasury.


```solidity
event VaultYieldDistributed(
    uint256 indexed vaultId, uint256 realizedYield, uint256 hedgerShare, uint256 userShare, uint256 treasuryShare
);
```

**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`vaultId`|`uint256`|Vault id whose yield was distributed|
|`realizedYield`|`uint256`|Total USDC yield realized from the adapter (6 decimals)|
|`hedgerShare`|`uint256`|USDC routed to the hedger funding recipient (6 decimals)|
|`userShare`|`uint256`|USDC credited into the stQEURO vault as QEURO backing (6 decimals)|
|`treasuryShare`|`uint256`|USDC routed to the treasury (6 decimals)|

### FundingRateUpdated
Emitted when governance updates the annualized hedger funding rate.


```solidity
event FundingRateUpdated(uint256 oldRateBps, uint256 newRateBps);
```

**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`oldRateBps`|`uint256`|Previous funding rate (basis points)|
|`newRateBps`|`uint256`|New funding rate (basis points)|

### HedgerYieldRecipientUpdated
Emitted when the hedger yield recipient is updated by governance.


```solidity
event HedgerYieldRecipientUpdated(address indexed oldRecipient, address indexed newRecipient);
```

**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`oldRecipient`|`address`|Previous recipient address|
|`newRecipient`|`address`|New recipient address|

### UsdcWithdrawnFromExternalVault

```solidity
event UsdcWithdrawnFromExternalVault(uint256 indexed vaultId, uint256 indexed usdcAmount, uint256 principalInVault);
```

### HedgerRewardFeeSplitUpdated

```solidity
event HedgerRewardFeeSplitUpdated(uint256 previousSplit, uint256 newSplit);
```

### OracleUpdated
Emitted when the oracle address is changed via updateOracle


```solidity
event OracleUpdated(address indexed oldOracle, address indexed newOracle);
```

### ProtocolFeeRouted

```solidity
event ProtocolFeeRouted(string sourceType, uint256 totalFee, uint256 hedgerReserveShare, uint256 collectorShare);
```

### VaultYieldBreakdown
Retired hedger base (always zero) and staking haircut, in USDC (6 decimals).


```solidity
event VaultYieldBreakdown(uint256 indexed vaultId, uint256 hedgerBase, uint256 stakingYieldHaircut);
```

### HedgerStakingYieldHaircutUpdated
Governance changed the percentage of gross staking yield paid to the hedger.


```solidity
event HedgerStakingYieldHaircutUpdated(uint256 oldBps, uint256 newBps);
```

### ExecutionPricingConfigured
Emitted when governance configures the execution pricing module.


```solidity
event ExecutionPricingConfigured(address indexed module);
```

## Errors
### InsufficientCollateralization
Collateralization is below the minimum required to mint.

Included in the vault ABI for errors propagated by its linked pricing library.


```solidity
error InsufficientCollateralization();
```

### NoActiveHedgerLiquidity
Minting requires available liquidity from an active hedger.

Included in the vault ABI for errors propagated by its linked pricing library.


```solidity
error NoActiveHedgerLiquidity();
```

### PercentageTooHigh
Retired yield-fee validation error retained for ABI compatibility.


```solidity
error PercentageTooHigh();
```

### NotInitialized
Retained ABI error for staking recipients that have not initialized their share supply.

Emitted by the linked yield settlement library.


```solidity
error NotInitialized();
```

## Structs
### LiquidationCommitParams

```solidity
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
```

### MintCommitPayload

```solidity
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
```

### RedeemCommitPayload

```solidity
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
```
