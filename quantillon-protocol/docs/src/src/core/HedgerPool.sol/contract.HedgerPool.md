# HedgerPool
[Git Source](https://github.com/Quantillon-Labs/smart-contracts/blob/083874330beb67c980851f48832ef5faa68973d3/src/core/HedgerPool.sol)

**Inherits:**
Initializable, ReentrancyGuardUpgradeable, AccessControlUpgradeable, PausableUpgradeable, [SecureUpgradeable](/src/core/SecureUpgradeable.sol/abstract.SecureUpgradeable.md), [IVersioned](/src/interfaces/IVersioned.sol/interface.IVersioned.md)

**Title:**
HedgerPool

**Author:**
Quantillon Protocol - Nicolas Bellengé - @chewbaccoin

Optimized EUR/USD hedging pool for managing currency risk and providing yield

Optimized version with reduced contract size through library extraction and code consolidation
P&L Calculation Model:
Hedgers are SHORT EUR. FilledVolume is the remaining QEURO's original USDC cost.
unrealizedPnL = FilledVolume - (QEUROBacked * OraclePrice / 1e30).
effectiveMargin = margin + unrealizedPnL.
A redemption releases proportional original cost and realizes releasedCost - payout
into margin. realizedPnL is cumulative history only; it does not value remaining exposure.
Liquidation redemptions reduce margin and remaining cost proportionally.

**Note:**
security-contact: team@quantillon.money


## Constants
### GOVERNANCE_ROLE

```solidity
bytes32 public constant GOVERNANCE_ROLE = keccak256("GOVERNANCE_ROLE")
```


### EMERGENCY_ROLE

```solidity
bytes32 public constant EMERGENCY_ROLE = keccak256("EMERGENCY_ROLE")
```


### TIME_PROVIDER

```solidity
TimeProvider public immutable TIME_PROVIDER
```


### MAX_REWARD_FEE_SPLIT
Maximum allowed value for rewardFeeSplit


```solidity
uint256 public constant MAX_REWARD_FEE_SPLIT = 1e18
```


### MAX_UINT96_VALUE

```solidity
uint96 public constant MAX_UINT96_VALUE = type(uint96).max
```


### MAX_POSITION_SIZE

```solidity
uint256 public constant MAX_POSITION_SIZE = MAX_UINT96_VALUE
```


### MAX_MARGIN

```solidity
uint256 public constant MAX_MARGIN = MAX_UINT96_VALUE
```


### MAX_ENTRY_PRICE

```solidity
uint256 public constant MAX_ENTRY_PRICE = MAX_UINT96_VALUE
```


### MAX_LEVERAGE

```solidity
uint256 public constant MAX_LEVERAGE = type(uint16).max
```


### MAX_MARGIN_RATIO

```solidity
uint256 public constant MAX_MARGIN_RATIO = 5000
```


### DEFAULT_MIN_MARGIN_RATIO_BPS
Governance floor for `coreParams.minMarginRatio`: `configureRiskAndFees` cannot set the
minimum margin ratio below 250 bps (2.5% of exposure). The launch default written by
`initialize` stays 500 bps (5%); lowering the live value toward this floor is an explicit
governance decision (margin-rebalancing target, 2026-09).


```solidity
uint256 public constant DEFAULT_MIN_MARGIN_RATIO_BPS = 250
```


### MAX_CONFIGURABLE_LEVERAGE
Ceiling for `coreParams.maxLeverage` accepted by `configureRiskAndFees`.
A position's margin ratio is `10000 / leverage` bps, so the leverage implied by the
`DEFAULT_MIN_MARGIN_RATIO_BPS` floor is `10000 / 250` = 40x. The setter previously
capped leverage at 20x, which contradicted that floor: a 2.5% margin ratio was
permitted by `validateMarginRatio` and by the collateral-based fill capacity, but
could not be configured or opened. This constant realigns the two bounds.


```solidity
uint256 public constant MAX_CONFIGURABLE_LEVERAGE = 40
```


### MAX_UINT128_VALUE

```solidity
uint128 public constant MAX_UINT128_VALUE = type(uint128).max
```


### MAX_TOTAL_MARGIN

```solidity
uint256 public constant MAX_TOTAL_MARGIN = MAX_UINT128_VALUE
```


### MAX_TOTAL_EXPOSURE

```solidity
uint256 public constant MAX_TOTAL_EXPOSURE = MAX_UINT128_VALUE
```


### MAX_REWARD_PERIOD

```solidity
uint256 public constant MAX_REWARD_PERIOD = 365 days
```


### QEURO_DUST_THRESHOLD
QEURO amounts (18 decimals) at or below this are treated as unredeemable rounding dust

Proportional round-down on redemptions/unstakes can strand a few wei of QEURO supply or
per-position backing that nobody can redeem (e.g. inside a stQEURO vault whose share
supply is zero). Exact-zero guards on those values dead-lock hedger exits and full margin
withdrawal forever. 1e12 wei = 1e-6 QEURO, worth at most ~one USDC unit (6 decimals) —
economically indistinguishable from zero while 30 orders of magnitude below real supply.


```solidity
uint256 public constant QEURO_DUST_THRESHOLD = 1e12
```


## State Variables
### usdc

```solidity
IERC20 public usdc
```


### oracle

```solidity
IOracle public oracle
```


### yieldShift

```solidity
IYieldShift public yieldShift
```


### vault

```solidity
IQuantillonVault public vault
```


### treasury

```solidity
address public treasury
```


### coreParams

```solidity
CoreParams public coreParams
```


### totalMargin

```solidity
uint256 public totalMargin
```


### totalExposure

```solidity
uint256 public totalExposure
```


### totalFilledExposure

```solidity
uint256 public totalFilledExposure
```


### singleHedger
Address of the single hedger allowed to open positions

This replaces the previous multi-hedger whitelist model

ARCHITECTURAL CONSTRAINT — Only one hedger can exist at a time.
If the single hedger exits or becomes unavailable, the protocol's hedging
guarantee collapses. Multi-hedger support requires a protocol redesign.


```solidity
address public singleHedger
```


### minPositionHoldBlocks
Minimum blocks a position must be held before closing (~60s on mainnet)


```solidity
uint256 public minPositionHoldBlocks = 5
```


### minMarginAmount
Minimum USDC margin required to open a position (prevents dust / unliquidatable positions)


```solidity
uint256 public minMarginAmount = 100e6
```


### pendingRewardWithdrawals
Pending reward withdrawals for hedgers whose direct transfer failed (e.g. USDC blacklist)


```solidity
mapping(address => uint256) public pendingRewardWithdrawals
```


### feeCollector
Address of the FeeCollector that receives margin fees


```solidity
address public feeCollector
```


### rewardFeeSplit
Share of protocol fees routed to the local reward reserve (1e18 = 100%)


```solidity
uint256 public rewardFeeSplit
```


### __deprecated_pendingSingleHedger
Vestigial: retained as private to preserve the live proxy
storage layout; the public getters were removed (dead — never set/read).


```solidity
address private __deprecated_pendingSingleHedger
```


### __deprecated_singleHedgerPendingAt

```solidity
uint256 private __deprecated_singleHedgerPendingAt
```


### positions

```solidity
mapping(uint256 => HedgePosition) public positions
```


### hedgerRewards

```solidity
mapping(address => HedgerRewardState) private hedgerRewards
```


### hedgerActivePositionId
Maps hedger address to their active position ID (0 = no active position)

Used to track the single hedger's position in single hedger model


```solidity
mapping(address => uint256) private hedgerActivePositionId
```


### hedgerLastRewardBlock

```solidity
mapping(address => uint256) public hedgerLastRewardBlock
```


### costBasisAccountingInitialized
Whether remaining-cost accounting has been initialized for this proxy.

Appended storage; existing proxies must activate while paused and fully settled.


```solidity
bool public costBasisAccountingInitialized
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
|`<none>`|`string`|Semantic version string (e.g. "1.0.0").|


### executeWithReference

Execute a hedger operation with an atomically refreshed signed reference.

The linked library preserves msg.sender and uses the governed oracle binding.

**Notes:**
- security: Only enter, exit, remove-margin and emergency-close selectors are allowed.

- validation: Source signature, original observation age and existing operation guards.

- state-changes: Reference cache and the selected operation's normal accounting.

- events: ReferenceAccepted and existing operation events.

- errors: Propagates reference validation and operation errors atomically.

- reentrancy: The selected operation retains its nonReentrant modifier.

- access: The selected operation checks the original caller's permissions.

- oracle: Signed reference via the active market oracle; no execution quote consumed.


```solidity
function executeWithReference(bytes calldata callData, bytes calldata authorization)
    external
    returns (bytes memory result);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`callData`|`bytes`|Complete calldata of the allowed hedger operation.|
|`authorization`|`bytes`|ABI-encoded reference report and signature.|

**Returns**

|Name|Type|Description|
|----|----|-----------|
|`result`|`bytes`|The selected operation's return data.|


### removeMarginWithReference

Withdraw margin with a signed reference in one atomic transaction.

Typed parameters let Roles constrain the position and amount without authorizing arbitrary calldata.

**Notes:**
- security: Preserves caller identity and all removeMargin guards.

- validation: Validated reference, ownership, collateralization and withdrawal bounds.

- state-changes: Reference and margin accounting revert together on failure.

- events: ReferenceAccepted and margin withdrawal events.

- errors: Propagates source validation and removeMargin errors.

- reentrancy: removeMargin retains its nonReentrant guard.

- access: Position owner; adds no withdrawal authority.

- oracle: Governed signed reference source, submitted within this transaction.


```solidity
function removeMarginWithReference(uint256 positionId, uint256 amount, bytes calldata authorization)
    external
    returns (bytes memory);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`positionId`|`uint256`|Position owned by the caller.|
|`amount`|`uint256`|USDC margin to withdraw, in 6 decimals.|
|`authorization`|`bytes`|ABI-encoded reference report and signature.|

**Returns**

|Name|Type|Description|
|----|----|-----------|
|`<none>`|`bytes`|ABI-encoded result of the underlying withdrawal (empty on success).|


### onlyVault


```solidity
modifier onlyVault() ;
```

### onlySelf


```solidity
modifier onlySelf() ;
```

### _onlySelf

Reverts unless caller is this contract.

Internal guard used by `onlySelf` commit helpers invoked via explicit self-calls.

**Notes:**
- security: Prevents direct external invocation of self-call commit paths.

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

### _onlyVault

Reverts if caller is not the vault contract

Used by onlyVault modifier; restricts vault-only callbacks (e.g. realized P&L)

**Notes:**
- security: Access control for vault callbacks

- validation: msg.sender must equal vault

- state-changes: None

- events: None

- errors: OnlyVault if caller not vault

- reentrancy: No external calls

- access: Internal; used by modifier

- oracle: None


```solidity
function _onlyVault() internal view;
```

### constructor

Initializes the HedgerPool contract with a time provider

Constructor that sets up the time provider and disables initializers for upgrade safety

**Notes:**
- security: Validates that the time provider is not zero address

- validation: Ensures TIME_PROVIDER is a valid contract address

- state-changes: Sets TIME_PROVIDER and disables initializers

- events: None

- errors: Throws ZeroAddress if _TIME_PROVIDER is address(0)

- reentrancy: Not applicable - constructor

- access: Public constructor

- oracle: Not applicable


```solidity
constructor(TimeProvider _TIME_PROVIDER) ;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`_TIME_PROVIDER`|`TimeProvider`|The time provider contract for timestamp management|


### _protocolTime

Returns canonical protocol time from this contract's TimeProvider

Overrides the SecureUpgradeable base, which returns `block.timestamp`.

**Notes:**
- security: Reads the immutable TimeProvider set at construction

- validation: None required

- state-changes: None

- events: None

- errors: None

- reentrancy: Read-only helper; no state mutation

- access: Internal helper

- oracle: No oracle dependencies


```solidity
function _protocolTime() internal view override returns (uint256);
```
**Returns**

|Name|Type|Description|
|----|----|-----------|
|`<none>`|`uint256`|Canonical protocol time in seconds|


### initialize

Initializes the HedgerPool with contracts and parameters

This function configures:
1. Access roles and permissions
2. References to external contracts
3. Default protocol parameters
4. Security (pause, reentrancy, upgrades)

**Notes:**
- security: Validates input parameters and enforces security checks

- validation: Validates input parameters and business logic constraints

- state-changes: Initializes all contract state variables

- events: Emits relevant events for state changes

- errors: Throws custom errors for invalid conditions

- reentrancy: Protected by initializer modifier

- access: Restricted to initializer modifier

- oracle: No oracle dependencies


```solidity
function initialize(
    address admin,
    address _usdc,
    address _oracle,
    address _yieldShift,
    address _timelock,
    address _treasury,
    address _vault
) public initializer;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`admin`|`address`|Address with administrator privileges|
|`_usdc`|`address`|Address of the USDC token contract|
|`_oracle`|`address`|Address of the Oracle contract|
|`_yieldShift`|`address`|Address of the YieldShift contract|
|`_timelock`|`address`|Address of the timelock contract|
|`_treasury`|`address`|Address of the treasury contract|
|`_vault`|`address`|Address of the QuantillonVault contract|


### initializeCostBasisAccounting

Activates remaining-cost accounting on a settled, paused proxy.

Existing positions must be reconciled and closed before upgrading. Fresh deployments
activate in initialize. No active balances are converted by this entry point.

**Notes:**
- security: Governance-only, one-time activation with no outstanding exposure.

- validation: Requires no active position, margin, exposure, or QEURO above dust.

- state-changes: Sets the accounting initialization flag and initializer version.

- events: Emits Initialized through reinitializer.

- errors: InvalidPosition if settlement or activation preconditions are not met.

- reentrancy: No state-changing external calls.

- access: GOVERNANCE_ROLE while paused.

- oracle: No oracle dependencies.


```solidity
function initializeCostBasisAccounting() external reinitializer(2) whenPaused;
```

### _requireCostBasisAccounting

Requires the accounting model to be initialized before reading or settling exposure.

Prevents an existing proxy from interpreting unsettled position balances as remaining cost.

**Notes:**
- security: Blocks financial accounting until explicit activation.

- validation: Checks the appended initialization flag.

- state-changes: None.

- events: None.

- errors: InvalidPosition before activation.

- reentrancy: No external calls.

- access: Internal.

- oracle: No oracle dependencies.


```solidity
function _requireCostBasisAccounting() private view;
```

### enterHedgePosition

Opens a new hedge position for a hedger

Position opening process:
1. Enforces single hedger access
2. Fetches current EUR/USD price from oracle
3. Calculates position size and validates parameters
4. Transfers USDC to vault for unified liquidity
5. Creates position record and updates hedger stats

Security features:
1. Flash loan protection via secureNonReentrant
2. Single-hedger gate
3. Parameter validation (leverage, amounts)
4. Oracle price validation

**Notes:**
- security: Validates input parameters and enforces security checks

- validation: Validates amount > 0, leverage within limits, and active single hedger

- state-changes: Creates new position, updates hedger stats, transfers USDC to vault

- events: Emits HedgePositionOpened with position details

- errors: Throws custom errors for invalid conditions

- reentrancy: Protected by secureNonReentrant modifier and proper CEI pattern

- access: Restricted to configured single hedger

- oracle: Requires fresh oracle price data


```solidity
function enterHedgePosition(uint256 usdcAmount, uint256 leverage)
    external
    whenNotPaused
    nonReentrant
    returns (uint256 positionId);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`usdcAmount`|`uint256`|Amount of USDC to deposit as margin (6 decimals)|
|`leverage`|`uint256`|Leverage multiplier for the position (1-20x)|

**Returns**

|Name|Type|Description|
|----|----|-----------|
|`positionId`|`uint256`|Unique identifier for the new position|


### _enterHedgePositionCommit

Commits single-hedger position opening state and interactions

Called via `this._enterHedgePositionCommit(...)` from `enterHedgePosition` after checks/calculation phase.

**Notes:**
- security: Self-call gate (`onlySelf`) ensures this function cannot be invoked directly by external callers

- validation: Assumes upstream validation already enforced bounds and authorization

- state-changes: Writes position storage, hedger active position pointer, and aggregate margin/exposure totals

- events: Emits `HedgePositionOpened`

- errors: Token/vault calls may revert and bubble up errors

- reentrancy: Executed from `nonReentrant` parent; follows checks/effects/interactions split

- access: External function restricted to self-call path

- oracle: No direct oracle dependency (uses pre-validated input price)


```solidity
function _enterHedgePositionCommit(
    address hedger,
    uint256 usdcAmount,
    uint256 leverage,
    uint256 currentTime,
    uint256 eurUsdPrice,
    uint256 netMargin,
    uint256 positionSize
) external onlySelf returns (uint256 positionId);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`hedger`|`address`|Hedger address opening the position|
|`usdcAmount`|`uint256`|USDC principal transferred from hedger to vault|
|`leverage`|`uint256`|Leverage selected for the position|
|`currentTime`|`uint256`|Current protocol timestamp used for position timing fields|
|`eurUsdPrice`|`uint256`|Validated EUR/USD price used as entry price|
|`netMargin`|`uint256`|Net margin after entry fee deduction|
|`positionSize`|`uint256`|Position notional derived from margin and leverage|

**Returns**

|Name|Type|Description|
|----|----|-----------|
|`positionId`|`uint256`|Created position identifier (single-position model => `1`)|


### _packHedgeEventData

Packs position fields into the bytes32 carried by hedge-position events

Layout (MSB->LSB): [255:160] positionSize (uint96) | [159:64] margin (uint96)
| [63:48] leverage (uint16) | [47:0] reserved. Used by HedgePositionOpened,
HedgePositionClosed and MarginUpdated so indexers can read position state from the event.

**Notes:**
- security: No security implications - pure bit-packing of already-validated values

- validation: No validation - caller supplies struct-typed values

- state-changes: None - pure function

- events: None

- errors: None

- reentrancy: Not applicable - pure function

- access: Internal - no access restrictions

- oracle: Not applicable - no oracle dependency


```solidity
function _packHedgeEventData(uint96 positionSize_, uint96 margin_, uint16 leverage_)
    internal
    pure
    returns (bytes32);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`positionSize_`|`uint96`|Position size to pack (uint96)|
|`margin_`|`uint96`|Margin to pack (uint96)|
|`leverage_`|`uint16`|Leverage to pack (uint16)|

**Returns**

|Name|Type|Description|
|----|----|-----------|
|`<none>`|`bytes32`|Packed bytes32 event payload|


### _initializeOpenedPosition


```solidity
function _initializeOpenedPosition(
    HedgePosition storage position,
    address hedger,
    uint256 positionSize,
    uint256 netMargin,
    uint256 currentTime,
    uint256 leverage,
    uint256 eurUsdPrice
) private;
```

### exitHedgePosition

Closes an existing hedge position

Position closing process:
1. Validates position ownership and active status
2. Checks protocol collateralization safety
3. Calculates current PnL based on price change
4. Determines net payout to hedger
5. Updates hedger stats and removes position
6. Withdraws USDC from vault for hedger payout

Security features:
1. Position ownership validation
2. Protocol collateralization safety check
3. Pause protection

**Notes:**
- security: Validates input parameters and enforces security checks

- validation: Validates position ownership, active status, and protocol safety

- state-changes: Closes position, updates hedger stats, withdraws USDC from vault

- events: Emits HedgePositionClosed with position details

- errors: Throws custom errors for invalid conditions

- reentrancy: Protected by nonReentrant modifier

- access: Restricted to position owner

- oracle: Requires fresh oracle price data


```solidity
function exitHedgePosition(uint256 positionId) external whenNotPaused nonReentrant returns (int256 pnl);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`positionId`|`uint256`|Unique identifier of the position to close|

**Returns**

|Name|Type|Description|
|----|----|-----------|
|`pnl`|`int256`|Profit or loss from the position (positive = profit, negative = loss)|


### _exitHedgePositionCommit


```solidity
function _exitHedgePositionCommit(address hedger, uint256 positionId) private returns (int256 pnl);
```

### addMargin

Adds additional margin to an existing hedge position

Margin addition process:
1. Validates position ownership and active status
2. Validates amount is positive
3. Checks liquidation cooldown and pending liquidation status
4. Transfers USDC from hedger to vault
5. Updates position margin and hedger stats

Security features:
1. Flash loan protection
2. Position ownership validation
3. Liquidation cooldown validation

**Notes:**
- security: Validates input parameters and enforces security checks

- validation: Validates position ownership, active status, positive amount, liquidation cooldown

- state-changes: Updates position margin, hedger stats, transfers USDC to vault

- events: Emits MarginAdded with position details

- errors: Throws custom errors for invalid conditions

- reentrancy: Protected by reentrancy guard

- access: Restricted to position owner

- oracle: No oracle dependencies


```solidity
function addMargin(uint256 positionId, uint256 amount) external whenNotPaused nonReentrant;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`positionId`|`uint256`|Unique identifier of the position|
|`amount`|`uint256`|Amount of USDC to add as margin (6 decimals)|


### _routeHedgeFee

Routes a hedge fee between the HedgerPool reward reserve and the FeeCollector

Shared by addMargin, position entry, and position exit so every hedge-fee path
routes identically. The reserve share physically remains in this
contract's USDC balance (the reward reserve); the collector share is forwarded to
the FeeCollector. Assumes the gross fee USDC is already held by this contract.

**Notes:**
- security: Moves already-collected fee USDC only; no authority change

- validation: No-op when fee is zero

- state-changes: Increases FeeCollector allowance; reserve share stays as USDC balance

- events: Emits RewardReserveFunded for the reserve share

- errors: Propagates FeeCollector failures

- reentrancy: Called within nonReentrant flows

- access: Private helper

- oracle: No oracle dependency


```solidity
function _routeHedgeFee(address funder, uint256 fee, string memory sourceType) private;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`funder`|`address`|Address credited as the reserve funder in the emitted event|
|`fee`|`uint256`|Total fee amount in USDC (6 decimals)|
|`sourceType`|`string`|Source tag forwarded to FeeCollector accounting|


### removeMargin

Removes margin from an existing hedge position

Margin removal process:
1. Validates position ownership and active status
2. Validates amount is positive
3. Validates margin operation maintains minimum margin ratio
4. Updates position margin and hedger stats
5. Withdraws USDC from vault to hedger

Security features:
1. Flash loan protection
2. Position ownership validation
3. Minimum margin ratio validation

**Notes:**
- security: Validates input parameters and enforces security checks

- validation: Validates position ownership, active status, positive amount, minimum margin ratio

- state-changes: Updates position margin, hedger stats, withdraws USDC from vault

- events: Emits MarginUpdated with position details

- errors: Throws custom errors for invalid conditions

- reentrancy: Protected by reentrancy guard

- access: Restricted to position owner

- oracle: No oracle dependencies


```solidity
function removeMargin(uint256 positionId, uint256 amount) external whenNotPaused nonReentrant;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`positionId`|`uint256`|Unique identifier of the position|
|`amount`|`uint256`|Amount of USDC to remove from margin (6 decimals)|


### _validatePositionHealthAfterMarginRemoval


```solidity
function _validatePositionHealthAfterMarginRemoval(HedgePosition storage position, uint256 newMargin) private;
```

### _removeMarginCommit


```solidity
function _removeMarginCommit(
    uint256 positionId,
    uint256 newMargin,
    uint256 newPositionSize,
    uint256 deltaPositionSize,
    uint256 amount
) private;
```

### recordUserMint

Records a user mint and allocates hedger fills proportionally

Callable only by QuantillonVault to sync hedger exposure with user activity

**Notes:**
- security: Only callable by the vault; amount must be positive

- validation: Validates the amount and price are greater than zero

- state-changes: Updates total filled exposure and per-position fills

- events: None

- errors: Reverts with `InvalidAmount`, `InvalidOraclePrice`, `NoActiveHedgerLiquidity`, or `InsufficientHedgerCapacity`

- reentrancy: Not applicable (no external calls besides trusted helpers)

- access: Restricted to `QuantillonVault`

- oracle: Uses provided price to avoid duplicate oracle calls


```solidity
function recordUserMint(uint256 usdcAmount, uint256 fillPrice, uint256 qeuroAmount)
    external
    onlyVault
    whenNotPaused;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`usdcAmount`|`uint256`|Net USDC amount that was minted into QEURO (6 decimals)|
|`fillPrice`|`uint256`|EUR/USD oracle price (18 decimals) observed by the vault|
|`qeuroAmount`|`uint256`|QEURO amount that was minted (18 decimals)|


### recordUserRedeem

Records a user redemption and releases hedger fills proportionally

Callable only by QuantillonVault to sync hedger exposure with user activity

**Notes:**
- security: Only callable by the vault; amount must be positive

- validation: Validates the amount and price are greater than zero

- state-changes: Reduces total filled exposure and per-position fills

- events: None

- errors: Reverts with `InvalidAmount`, `InvalidOraclePrice`, or `InsufficientHedgerCapacity`

- reentrancy: Not applicable (no external calls besides trusted helpers)

- access: Restricted to `QuantillonVault`

- oracle: Uses provided price to avoid duplicate oracle calls


```solidity
function recordUserRedeem(uint256 usdcAmount, uint256 redeemPrice, uint256 qeuroAmount)
    external
    onlyVault
    whenNotPaused;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`usdcAmount`|`uint256`|Gross USDC amount redeemed from QEURO burn (6 decimals)|
|`redeemPrice`|`uint256`|EUR/USD oracle price (18 decimals) observed by the vault|
|`qeuroAmount`|`uint256`|QEURO amount that was redeemed (18 decimals)|


### recordLiquidationRedeem

Records a liquidation mode redemption - directly reduces hedger margin proportionally

Called by vault when protocol is in liquidation mode (CR ≤ 101%)
In liquidation mode, the ENTIRE hedger margin is considered at risk (unrealized P&L = -margin).
When users redeem, the hedger absorbs a pro-rata loss:
Formula: hedgerLoss = (qeuroAmount / totalQeuroSupply) × currentMargin
This loss is recorded as realized P&L and reduces the hedger's margin.
The qeuroBacked and filledVolume are also reduced proportionally.

**Notes:**
- security: Vault-only access prevents unauthorized calls

- validation: Validates qeuroAmount > 0, totalQeuroSupply > 0, position exists and is active

- state-changes: Reduces hedger margin, records realized P&L, reduces qeuroBacked and filledVolume

- events: Emits `MarginUpdated` when realized losses/profits modify margin

- errors: None (early returns for invalid states)

- reentrancy: Protected by whenNotPaused modifier

- access: Restricted to QuantillonVault via onlyVault modifier

- oracle: No oracle dependency - uses provided parameters


```solidity
function recordLiquidationRedeem(uint256 qeuroAmount, uint256 totalQeuroSupply) external onlyVault whenNotPaused;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`qeuroAmount`|`uint256`|Amount of QEURO being redeemed (18 decimals)|
|`totalQeuroSupply`|`uint256`|Total QEURO supply before redemption (18 decimals)|


### claimHedgingRewards

Claims hedging rewards for a hedger

Reward claiming process:
1. Calculates interest differential based on exposure and rates
2. Settles YieldShift rewards directly via `yieldShift.claimHedgerYield`
3. Updates hedger's last reward block
4. Pays interest-differential rewards from HedgerPool reserve
(or escrows into `pendingRewardWithdrawals` if transfer cannot complete)

Security features:
1. Reentrancy protection
2. Single-source settlement for YieldShift rewards (no double counting)

**Notes:**
- security: Validates input parameters and enforces security checks

- validation: Caller must be configured `singleHedger`

- state-changes: Updates hedger reward tracking and reward escrow state

- events: None (the HedgingRewardsClaimed event was removed in v1.0.1)

- errors: Throws custom errors for invalid conditions

- reentrancy: Protected by nonReentrant modifier

- access: Restricted to configured single hedger

- oracle: No oracle dependencies


```solidity
function claimHedgingRewards()
    external
    nonReentrant
    returns (uint256 interestDifferential, uint256 yieldShiftRewards, uint256 totalRewards);
```
**Returns**

|Name|Type|Description|
|----|----|-----------|
|`interestDifferential`|`uint256`|Interest differential rewards earned|
|`yieldShiftRewards`|`uint256`|Yield shift rewards earned|
|`totalRewards`|`uint256`|Total rewards claimed|


### withdrawPendingRewards

Withdraw rewards that could not be pushed due to USDC transfer failure (e.g. blacklist)

Pull-based fallback for hedgers whose push transfer failed in `claimHedgingRewards`.
Uses the `pendingRewardWithdrawals` mapping as a per-hedger escrow and sends the
entire pending amount to the provided `recipient` address.

**Notes:**
- security: Protected by `nonReentrant` and SafeERC20; only the hedger (msg.sender)
can withdraw their own pending rewards.

- validation: Reverts if `recipient` is the zero address or the caller has no
pending rewards recorded.

- state-changes: Reduces `pendingRewardWithdrawals[msg.sender]` by the paid amount and
transfers that USDC to `recipient`.

- events: No events emitted; off-chain indexers should track `pendingRewardWithdrawals`
and standard ERC20 `Transfer` events.

- errors: Reverts with `ZeroAddress` when `recipient` is zero, `InvalidAmount` when
there is no pending reward, and `InsufficientBalance` when the reward reserve
is currently empty; SafeERC20 may bubble up token errors.

- reentrancy: Protected by `nonReentrant`; external interaction is a single USDC transfer.

- access: External function callable by any hedger for their own pending rewards only.

- oracle: No oracle dependencies.


```solidity
function withdrawPendingRewards(address recipient) external nonReentrant;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`recipient`|`address`|Address that will receive the pending rewards; allows a blacklisted hedger to specify an alternative, non-blacklisted address.|


### getTotalEffectiveHedgerCollateral

Calculates total effective hedger collateral (margin + P&L) for the hedger position

Used by vault to determine protocol collateralization ratio
Formula breakdown:
1. unrealizedPnL = remainingCost - (qeuroBacked * price / 1e30).
2. effectiveCollateral = margin + unrealizedPnL, floored at zero.
Realized P&L is already included in margin. An unfilled position retains its margin.

**Notes:**
- security: View-only helper - no state changes, safe for external calls

- validation: Validates price > 0, position exists and is active

- state-changes: None - view function

- events: None - view function

- errors: None - returns 0 for invalid states

- reentrancy: Not applicable - view function

- access: Public - anyone can query effective collateral

- oracle: Takes the EUR/USD price as a parameter; caller must supply fresh oracle data


```solidity
function getTotalEffectiveHedgerCollateral(uint256 price) external view returns (uint256 t);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`price`|`uint256`|Current EUR/USD oracle price (18 decimals)|

**Returns**

|Name|Type|Description|
|----|----|-----------|
|`t`|`uint256`|Total effective collateral in USDC (6 decimals)|


### hasActiveHedger

Checks if there is an active hedger with an active position

Returns true if the single hedger has an active position

**Notes:**
- security: View-only helper - no state changes

- validation: None

- state-changes: None - view function

- events: None

- errors: None

- reentrancy: Not applicable - view function

- access: Public - anyone can query

- oracle: Not applicable


```solidity
function hasActiveHedger() external view returns (bool);
```
**Returns**

|Name|Type|Description|
|----|----|-----------|
|`<none>`|`bool`|True if hedger has an active position, false otherwise|


### configureRiskAndFees

Configures risk and fee parameters in a single governance transaction.

Applies a full snapshot update for risk bounds, fee rates, and reserve split configuration.

**Notes:**
- security: Restricted to governance; validates all bounds before state updates.

- validation: Enforces leverage/fee/rate limits and reward split cap.

- state-changes: Updates `coreParams`, `minPositionHoldBlocks`, `minMarginAmount`, and `rewardFeeSplit`.

- events: No dedicated event emitted.

- errors: Reverts on invalid role or any out-of-range config value.

- reentrancy: Not applicable - no external calls.

- access: Restricted to `GOVERNANCE_ROLE`.

- oracle: No oracle interaction.


```solidity
function configureRiskAndFees(HedgerRiskConfig calldata cfg) external;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`cfg`|`HedgerRiskConfig`|Struct containing risk and fee values to apply.|


### configureDependencies

Configures dependency addresses in a single governance transaction.

Changing `feeCollector` requires both governance and default-admin authority.

**Notes:**
- security: Restricted to governance; extra admin gate for fee collector changes.

- validation: Validates all dependency addresses are non-zero.

- state-changes: Updates `treasury`, `vault`, `oracle`, `yieldShift`, and `feeCollector`.

- events: No dedicated event emitted.

- errors: Reverts on invalid role, unauthorized fee collector change, or zero addresses.

- reentrancy: Not applicable - no external calls.

- access: Restricted to `GOVERNANCE_ROLE` (plus `DEFAULT_ADMIN_ROLE` for fee collector change).

- oracle: Updates the oracle dependency address.


```solidity
function configureDependencies(HedgerDependencyConfig calldata cfg) external;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`cfg`|`HedgerDependencyConfig`|Struct containing dependency addresses to apply.|


### emergencyClosePosition

Emergency closure of a hedge position by governance

Emergency closure process:
1. Validates emergency role and position ownership
2. Validates position is active
3. Updates hedger stats and removes position
4. Withdraws USDC from vault for hedger's margin

Security features:
1. Role-based access control (EMERGENCY_ROLE)
2. Position ownership validation

WARNING: unlike the normal `exitHedgePosition` flow, this deliberately does
NOT run `_validatePositionClosureSafety`. If invoked while QEURO is outstanding
(`vault.totalMinted() > 0`) it withdraws the hedger's full margin and can leave QEURO
under-collateralized, pushing redemptions into liquidation mode. This is an accepted
emergency escape hatch; the `EmergencyPositionClosed` event carries `outstandingQeuro`
so operators can detect and react when backing has been removed under an active supply.

**Notes:**
- security: Validates input parameters and enforces security checks

- validation: Validates emergency role, position ownership, active status

- state-changes: Closes position, updates hedger stats, withdraws USDC from vault

- events: Emits EmergencyPositionClosed with margin withdrawn and outstanding QEURO

- errors: Throws custom errors for invalid conditions

- reentrancy: Protected by nonReentrant modifier

- access: Restricted to EMERGENCY_ROLE

- oracle: Not applicable


```solidity
function emergencyClosePosition(address hedger, uint256 positionId) external nonReentrant;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`hedger`|`address`|Address of the hedger whose position to close|
|`positionId`|`uint256`|Unique identifier of the position to close|


### pause

Pauses all contract operations in case of emergency

Emergency function to halt all user interactions

**Notes:**
- security: Requires EMERGENCY_ROLE

- validation: None required

- state-changes: Sets contract to paused state

- events: Emits Paused event

- errors: Throws InvalidRole if caller lacks EMERGENCY_ROLE

- reentrancy: Not applicable

- access: Restricted to EMERGENCY_ROLE

- oracle: Not applicable


```solidity
function pause() external;
```

### unpause

Unpauses all contract operations after emergency pause

Emergency function to resume all user interactions

**Notes:**
- security: Requires EMERGENCY_ROLE

- validation: None required

- state-changes: Sets contract to unpaused state

- events: Emits Unpaused event

- errors: Throws InvalidRole if caller lacks EMERGENCY_ROLE

- reentrancy: Not applicable

- access: Restricted to EMERGENCY_ROLE

- oracle: Not applicable


```solidity
function unpause() external;
```

### recover

Recovers tokens (token != 0) or ETH (token == 0) to treasury

Emergency function to recover accidentally sent tokens or ETH

**Notes:**
- security: Requires DEFAULT_ADMIN_ROLE

- validation: Validates treasury address is set

- state-changes: Transfers tokens/ETH to treasury

- events: None

- errors: Throws InvalidRole if caller lacks DEFAULT_ADMIN_ROLE

- reentrancy: Protected by AdminFunctionsLibrary

- access: Restricted to DEFAULT_ADMIN_ROLE

- oracle: Not applicable


```solidity
function recover(address token, uint256 amount) external;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`token`|`address`|Address of token to recover (address(0) for ETH)|
|`amount`|`uint256`|Amount of tokens to recover (0 for all ETH)|


### setSingleHedger

Sets the single hedger address allowed to open positions

Single-hedger model. Bootstraps the hedger when none is set yet, otherwise performs a
synchronous reassignment that is only permitted while the fixed positionId 1 is
inactive (no live backing position). The legacy delayed multi-hedger rotation path
has been retired (see `applySingleHedgerRotation`, now disabled); reassigning while a
position is active would let a new hedger overwrite live exposure, so it reverts.

**Notes:**
- security: Validates input parameters and enforces security checks

- validation: Validates governance role, non-zero hedger, and inactive position on reassign

- state-changes: Updates singleHedger address

- events: Emits `SingleHedgerRotationApplied`

- errors: Reverts with InvalidAddress on zero hedger, HedgerHasActivePosition if reassigning while position 1 is active

- reentrancy: Not protected - governance function

- access: Restricted to GOVERNANCE_ROLE

- oracle: No oracle dependencies


```solidity
function setSingleHedger(address hedger) external;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`hedger`|`address`|Address of the single hedger|


### correctLegacyMargin

Credits the verified July 2026 legacy residue to the existing Safe position once.

Fixed Base pool, beneficiary, opening block and 388448 micro-USDC; no token movement.

**Notes:**
- security: Linked helper requires governance and a paused pool, and records replay protection.

- validation: Requires initialized accounting, matching totals and the exact unallocated backing.

- state-changes: Increases position/global margin and nominal exposure only.

- events: LegacyMarginCorrected.

- errors: Reverts on unauthorized, repeated or mismatched correction.

- reentrancy: Protected by nonReentrant; external reads are static.

- access: Governance only, enforced by the linked helper.

- oracle: No price dependency; original-cost accounting is used.


```solidity
function correctLegacyMargin() external nonReentrant;
```

### manageHedgerMigration

Manages a consensual transfer of the live hedge position to a contract wallet.

Current owner proposes, recipient accepts, governance executes while paused.

**Notes:**
- security: Three-party authorization, expiry and proposal nonce prevent unilateral transfers/replay.

- validation: Requires active remaining-cost accounting and a clean receiving hedger account.

- state-changes: Moves owner mappings and pool reward state; preserves all position economics.

- events: HedgerMigrationProposed, HedgerMigrationAccepted, HedgerMigrationCancelled, HedgerMigrationExecuted, SingleHedgerRotationApplied.

- errors: MigrationUnauthorized, InvalidMigration, MigrationExpired, MigrationNotAccepted, RecipientHasHedgerState, MigrationRequiresPause.

- reentrancy: Protected by nonReentrant; migration performs no external token calls.

- access: Current hedger, proposed recipient, or governance according to the action.

- oracle: No oracle dependency; no position revaluation.


```solidity
function manageHedgerMigration(HedgerPoolMigrationLibrary.Request calldata request) external nonReentrant;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`request`|`HedgerPoolMigrationLibrary.Request`|Action and exact proposal fields; proposalId is zero only for Propose.|


### hedgerMigration

Reads the currently proposed hedge ownership transfer.

Proposal data resides in a dedicated hashed storage namespace.

**Notes:**
- security: Read-only.

- validation: None.

- state-changes: None.

- events: None.

- errors: None.

- reentrancy: No state changes.

- access: Public.

- oracle: None.


```solidity
function hedgerMigration() external view returns (HedgerPoolMigrationLibrary.Proposal memory);
```
**Returns**

|Name|Type|Description|
|----|----|-----------|
|`<none>`|`HedgerPoolMigrationLibrary.Proposal`|Current proposal; zero fields indicate no pending transfer.|


### fundRewardReserve

Deposit USDC into the reward reserve so hedging rewards can be paid out.

Permissionless funding path; caller must approve USDC before calling.

**Notes:**
- security: Uses nonReentrant protection and pulls tokens from caller.

- validation: Reverts when `amount` is zero.

- state-changes: Transfers USDC into HedgerPool reward reserves.

- events: Emits `RewardReserveFunded`.

- errors: Reverts on zero amount or failed token transfer.

- reentrancy: Protected by `nonReentrant`.

- access: Public.

- oracle: No oracle interaction.


```solidity
function fundRewardReserve(uint256 amount) external nonReentrant;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`amount`|`uint256`|Amount of USDC to deposit (6 decimals).|


### _getValidOraclePrice

Gets a valid EUR/USD price from the oracle

Internal function to fetch and validate oracle price

**Notes:**
- security: Validates oracle price is valid

- validation: Validates oracle price is valid

- state-changes: No state changes

- events: No events emitted

- errors: Throws InvalidOraclePrice if price is invalid

- reentrancy: Not protected - internal function

- access: Internal function - no access restrictions

- oracle: Requires fresh oracle price data


```solidity
function _getValidOraclePrice() internal returns (uint256);
```
**Returns**

|Name|Type|Description|
|----|----|-----------|
|`<none>`|`uint256`|price Valid EUR/USD price from oracle|


### _validateRole

Validates that the caller has the required role

Internal function to check role-based access control

**Notes:**
- security: Validates caller has the specified role

- validation: Checks role against AccessControlLibrary

- state-changes: None (view function)

- events: None

- errors: Throws InvalidRole if caller lacks required role

- reentrancy: Not applicable - view function

- access: Internal function

- oracle: Not applicable


```solidity
function _validateRole(bytes32 role) internal view;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`role`|`bytes32`|The role to validate against|


### _finalizePosition

Removes a position from the hedger's position arrays

Finalizes position closure by updating hedger and protocol totals

Internal function to maintain position tracking arrays

Internal helper to clean up position state and update aggregate statistics

**Notes:**
- security: Validates position exists before removal

- validation: Ensures position exists in hedger's array

- state-changes: Removes position from arrays and updates indices

- events: None

- errors: Throws PositionNotFound if position doesn't exist

- reentrancy: Not applicable - internal function

- access: Internal function

- oracle: Not applicable

- security: Internal function - assumes all validations done by caller

- validation: Assumes marginDelta and exposureDelta are valid and don't exceed current totals

- state-changes: Decrements hedger margin/exposure, protocol totals, marks position inactive, updates hedger position tracking

- events: None - events emitted by caller

- errors: None - assumes valid inputs from caller

- reentrancy: Not applicable - internal function, no external calls

- access: Internal - only callable within contract

- oracle: Not applicable


```solidity
function _finalizePosition(
    address hedger,
    uint256 positionId,
    HedgePosition storage position,
    uint256 marginDelta,
    uint256 exposureDelta
) internal;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`hedger`|`address`|Address of the hedger whose position to remove|
|`positionId`|`uint256`|ID of the position to remove|
|`position`|`HedgePosition`|Storage reference to the position being finalized|
|`marginDelta`|`uint256`|Amount of margin being removed from the position|
|`exposureDelta`|`uint256`|Amount of exposure being removed from the position|


### _unwindFilledVolume

Unwinds filled volume from a position

Clears position's filled volume (no redistribution needed with single position)

**Notes:**
- security: Internal function - assumes position is valid and active

- validation: Validates totalFilledExposure >= cachedFilledVolume before decrementing

- state-changes: Clears position filledVolume, decrements totalFilledExposure

- events: No events emitted

- errors: Reverts with InsufficientHedgerCapacity if totalFilledExposure < cachedFilledVolume

- reentrancy: Protected by nonReentrant on all public entry points

- access: Internal - only callable within contract

- oracle: Not applicable


```solidity
function _unwindFilledVolume(HedgePosition storage position) internal;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`position`|`HedgePosition`|Storage reference to the position being unwound|


### _increaseFilledVolume

Allocates user mint exposure to the hedger position

Allocates `usdcAmount` to the single hedger position if healthy

**Notes:**
- security: Caller must ensure hedger position exists

- validation: Validates liquidity availability and capacity before allocation

- state-changes: Updates `filledVolume` and `totalFilledExposure`

- events: None

- errors: Reverts if capacity is insufficient or liquidity is absent

- reentrancy: Not applicable - internal function

- access: Internal helper

- oracle: Requires current oracle price to check position health


```solidity
function _increaseFilledVolume(uint256 usdcAmount, uint256 currentPrice, uint256 qeuroAmount) internal;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`usdcAmount`|`uint256`|Amount of USDC exposure to allocate (6 decimals)|
|`currentPrice`|`uint256`|Current EUR/USD oracle price supplied by the caller (18 decimals)|
|`qeuroAmount`|`uint256`|QEURO amount that was minted (18 decimals)|


### _decreaseFilledVolume

Releases exposure from the hedger position following a user redeem

Decreases fills from the single hedger position

**Notes:**
- security: Internal function - validates price and amounts

- validation: Validates usdcAmount > 0, redeemPrice > 0, and sufficient filled exposure

- state-changes: Decreases filledVolume, updates totalFilledExposure, calculates realized P&L

- events: Emits `MarginUpdated` when realized P&L changes margin

- errors: Reverts with InvalidOraclePrice, NoActiveHedgerLiquidity, or InsufficientHedgerCapacity

- reentrancy: Not applicable - internal function

- access: Internal helper only

- oracle: Uses provided redeemPrice parameter


```solidity
function _decreaseFilledVolume(uint256 usdcAmount, uint256 redeemPrice, uint256 qeuroAmount) internal;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`usdcAmount`|`uint256`|Amount of USDC to release (at redeem price) (6 decimals)|
|`redeemPrice`|`uint256`|Current EUR/USD oracle price (18 decimals) for P&L calculation|
|`qeuroAmount`|`uint256`|QEURO amount that was redeemed (18 decimals)|


### _applyFillChange

Applies a fill delta to a single position

Handles both increases and decreases while enforcing capacity constraints

**Notes:**
- security: Caller must ensure the storage reference is valid

- validation: Validates capacity or availability before applying the delta

- state-changes: Updates the position’s `filledVolume`

- events: None

- errors: Reverts with `InsufficientHedgerCapacity` on invalid operations

- reentrancy: Not applicable - internal function

- access: Internal helper

- oracle: Not applicable


```solidity
function _applyFillChange(HedgePosition storage position, uint256 delta, bool increase) internal;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`position`|`HedgePosition`|Storage pointer to the position struct|
|`delta`|`uint256`|Amount of fill change to apply|
|`increase`|`bool`|True to increase fill, false to decrease|


### _updateEntryPriceAfterFill

Updates weighted-average entry price after new fills

Calculates new weighted average entry price when position receives new fills

**Notes:**
- security: Internal function - validates price is valid

- validation: Validates price > 0 and price <= type(uint96).max

- state-changes: Updates pos.entryPrice with weighted average

- events: None

- errors: Throws InvalidOraclePrice if price is invalid

- reentrancy: Not applicable - internal function

- access: Internal helper only

- oracle: Uses provided price parameter


```solidity
function _updateEntryPriceAfterFill(HedgePosition storage pos, uint256 prevFilled, uint256 delta, uint256 price)
    internal;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`pos`|`HedgePosition`|Storage pointer to the position struct|
|`prevFilled`|`uint256`|Previous filled volume before the new fill|
|`delta`|`uint256`|Amount of new fill being added|
|`price`|`uint256`|Current EUR/USD oracle price for the new fill (18 decimals)|


### _processRedeem

Realizes the redeemed QEURO's P&L and releases its original cost.

The realized delta is proportional remaining cost minus the redeemed amount's
current USDC value. Historical realized P&L is informational only.

**Notes:**
- security: Records each redeemed portion's profit or loss exactly once.

- validation: Caller bounds qeuroAmount to the position's current backing.

- state-changes: Updates margin, realized history, position size and remaining cost.

- events: None.

- errors: InvalidAmount if realized P&L exceeds the packed signed range.

- reentrancy: No external untrusted calls.

- access: Internal.

- oracle: Uses the caller's validated price.


```solidity
function _processRedeem(
    uint256 posId,
    HedgePosition storage pos,
    uint256 share,
    uint256 filledBefore,
    uint256 price,
    uint256 qeuroAmount
) internal;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`posId`|`uint256`|Position identifier.|
|`pos`|`HedgePosition`|Position storage reference.|
|`share`|`uint256`|Original USDC cost released by this redemption.|
|`filledBefore`|`uint256`|Original USDC cost of the remaining position before redemption.|
|`price`|`uint256`|Validated EUR/USD price, 18 decimals.|
|`qeuroAmount`|`uint256`|Redeemed QEURO, 18 decimals.|


### _applyRealizedPnLToMargin

Applies realized P&L to position margin and emits MarginUpdated

Handles both profit and loss branches in a single path to keep bytecode compact.

**Notes:**
- security: Internal accounting helper called after redemption validations.

- validation: Handles zero delta and relies on library-validated transition bounds.

- state-changes: Updates `totalMargin`, `pos.margin`, and `pos.positionSize`.

- events: Emits `MarginUpdated` when `realizedDelta != 0`.

- errors: Reverts only through downstream arithmetic/library checks.

- reentrancy: Not applicable - internal function with no external calls.

- access: Internal helper only.

- oracle: No oracle interaction.


```solidity
function _applyRealizedPnLToMargin(uint256, HedgePosition storage pos, int256 realizedDelta) internal;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`<none>`|`uint256`||
|`pos`|`HedgePosition`|Position storage reference|
|`realizedDelta`|`int256`|Realized P&L amount (positive = profit, negative = loss)|


### _checkpointRewards

Checkpoints the configured hedger's interest reward before exposure changes.

No-op when no hedger is configured.

**Notes:**
- security: Uses the linked accounting library and existing reward storage.

- validation: Applies the configured reward-period cap and overflow guard.

- state-changes: Updates pending rewards and the hedger's accrual timestamp.

- events: None.

- errors: RewardOverflow when pending accounting exceeds uint128.

- reentrancy: No external calls.

- access: Internal.

- oracle: No oracle dependency.


```solidity
function _checkpointRewards() private;
```

## Events
### LegacyMarginCorrected

```solidity
event LegacyMarginCorrected(bytes32 indexed correctionId, address indexed hedger, uint256 amount);
```

### HedgePositionOpened

```solidity
event HedgePositionOpened(address indexed hedger, uint256 indexed positionId, bytes32 packedData);
```

### HedgePositionClosed

```solidity
event HedgePositionClosed(address indexed hedger, uint256 indexed positionId, bytes32 packedData);
```

### MarginUpdated

```solidity
event MarginUpdated(address indexed hedger, uint256 indexed positionId, bytes32 packedData);
```

### ETHRecovered

```solidity
event ETHRecovered(address indexed to, uint256 indexed amount);
```

### RewardReserveFunded
Emitted when USDC is deposited into the reward reserve


```solidity
event RewardReserveFunded(address indexed funder, uint256 amount);
```

### HedgerMigrationProposed

```solidity
event HedgerMigrationProposed(
    bytes32 indexed proposalId, address indexed previousHedger, address indexed newHedger, uint64 expiresAt
);
```

### HedgerMigrationAccepted

```solidity
event HedgerMigrationAccepted(bytes32 indexed proposalId);
```

### HedgerMigrationCancelled

```solidity
event HedgerMigrationCancelled(bytes32 indexed proposalId);
```

### HedgerMigrationExecuted

```solidity
event HedgerMigrationExecuted(
    bytes32 indexed proposalId, address indexed previousHedger, address indexed newHedger
);
```

### SingleHedgerRotationApplied

```solidity
event SingleHedgerRotationApplied(address indexed previousHedger, address indexed newHedger);
```

### EmergencyPositionClosed
Emitted when EMERGENCY_ROLE force-closes a position.

When `outstandingQeuro` is non-zero the closure withdraws hedger margin while QEURO is
still outstanding, which reduces protocol collateralization and may push redemptions
into liquidation mode. This is an intentional emergency escape hatch; the event exists
so monitoring/alerting can detect when backing has been removed under an active supply.


```solidity
event EmergencyPositionClosed(
    address indexed hedger, uint256 indexed positionId, uint256 marginWithdrawn, uint256 outstandingQeuro
);
```

**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`hedger`|`address`|Hedger whose position was force-closed|
|`positionId`|`uint256`|Closed position id|
|`marginWithdrawn`|`uint256`|Margin (USDC, 6 decimals) returned to the hedger from the vault|
|`outstandingQeuro`|`uint256`|QEURO still outstanding at closure time (18 decimals); non-zero means under-backed|

## Errors
### PositionClosureRestricted

```solidity
error PositionClosureRestricted();
```

### LegacyCorrectionUnauthorized

```solidity
error LegacyCorrectionUnauthorized();
```

### LegacyCorrectionStateMismatch

```solidity
error LegacyCorrectionStateMismatch();
```

### LegacyCorrectionAlreadyApplied

```solidity
error LegacyCorrectionAlreadyApplied();
```

### ConfigValueTooHigh

```solidity
error ConfigValueTooHigh();
```

### ConfigValueTooLow

```solidity
error ConfigValueTooLow();
```

### FeeTooHigh

```solidity
error FeeTooHigh();
```

### InsufficientBalance

```solidity
error InsufficientBalance();
```

### YieldClaimFailed

```solidity
error YieldClaimFailed();
```

## Structs
### CoreParams

```solidity
struct CoreParams {
    uint64 minMarginRatio;
    uint16 maxLeverage;
    uint16 entryFee;
    uint16 exitFee;
    uint16 marginFee;
    uint16 eurInterestRate;
    uint16 usdInterestRate;
    uint8 reserved;
}
```

### HedgerRiskConfig

```solidity
struct HedgerRiskConfig {
    uint256 minMarginRatio;
    uint256 maxLeverage;
    uint256 minPositionHoldBlocks;
    uint256 minMarginAmount;
    uint256 eurInterestRate;
    uint256 usdInterestRate;
    uint256 entryFee;
    uint256 exitFee;
    uint256 marginFee;
    uint256 rewardFeeSplit;
}
```

### HedgerDependencyConfig

```solidity
struct HedgerDependencyConfig {
    address treasury;
    address vault;
    address oracle;
    address yieldShift;
    address feeCollector;
}
```

### HedgePosition

```solidity
struct HedgePosition {
    address hedger;
    uint96 positionSize;
    uint96 filledVolume; // Remaining original USDC cost of qeuroBacked
    uint96 margin;
    uint96 entryPrice;
    uint32 entryTime;
    uint32 lastUpdateTime;
    int128 unrealizedPnL;
    int128 realizedPnL; // Informational history; already reflected in margin
    uint16 leverage;
    bool isActive;
    uint128 qeuroBacked; // Exact QEURO amount backed by this position (18 decimals)
    uint64 openBlock; // Block number when position was opened (for min hold period)
}
```

### HedgerRewardState

```solidity
struct HedgerRewardState {
    uint128 pendingRewards;
    uint64 lastRewardClaim;
}
```
