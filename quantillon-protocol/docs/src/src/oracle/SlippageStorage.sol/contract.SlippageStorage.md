# SlippageStorage
[Git Source](https://github.com/Quantillon-Labs/smart-contracts/blob/083874330beb67c980851f48832ef5faa68973d3/src/oracle/SlippageStorage.sol)

**Inherits:**
[ISlippageStorage](/src/interfaces/ISlippageStorage.sol/interface.ISlippageStorage.md), Initializable, AccessControlUpgradeable, PausableUpgradeable, UUPSUpgradeable, [IVersioned](/src/interfaces/IVersioned.sol/interface.IVersioned.md)

**Title:**
SlippageStorage

**Author:**
Quantillon Protocol - Nicolas Bellengé - @chewbaccoin

On-chain storage for EUR/USD order book slippage data published by the Slippage Monitor service

Key features:
- WRITER_ROLE publishes slippage snapshots (mid price, spread, depth, worst-case bps)
- Rate-limited writes: rejects updates within minUpdateInterval unless deviation > threshold
- MANAGER_ROLE configures interval and threshold parameters
- Pausable by EMERGENCY_ROLE
- UUPS upgradeable

**Note:**
security-contact: team@quantillon.money


## Constants
### SOURCE_LIGHTER
Source ID for Lighter DEX (maps to legacy _snapshot slot for backward compat)


```solidity
uint8 public constant SOURCE_LIGHTER = 0
```


### SOURCE_HYPERLIQUID
Source ID for Hyperliquid DEX


```solidity
uint8 public constant SOURCE_HYPERLIQUID = 1
```


### WRITER_ROLE
Role for the off-chain publisher service wallet


```solidity
bytes32 public constant WRITER_ROLE = keccak256("WRITER_ROLE")
```


### MANAGER_ROLE
Role for config management (interval, threshold)


```solidity
bytes32 public constant MANAGER_ROLE = keccak256("MANAGER_ROLE")
```


### EMERGENCY_ROLE
Role for emergency pause/unpause


```solidity
bytes32 public constant EMERGENCY_ROLE = keccak256("EMERGENCY_ROLE")
```


### UPGRADER_ROLE
Role for UUPS upgrades


```solidity
bytes32 public constant UPGRADER_ROLE = keccak256("UPGRADER_ROLE")
```


### MAX_UPDATE_INTERVAL
Max allowed minUpdateInterval (1 hour)


```solidity
uint48 public constant MAX_UPDATE_INTERVAL = 3600
```


### MAX_DEVIATION_THRESHOLD
Max allowed deviation threshold (500 bps = 5%)


```solidity
uint16 public constant MAX_DEVIATION_THRESHOLD = 500
```


### TIME_PROVIDER
Shared time provider for deterministic timestamp reads


```solidity
TimeProvider public immutable TIME_PROVIDER
```


## State Variables
### _snapshot
Current slippage snapshot (2 packed storage slots)


```solidity
SlippageSnapshot private _snapshot
```


### minUpdateInterval
Minimum seconds between successive updates (rate limit)


```solidity
uint48 public override minUpdateInterval
```


### deviationThresholdBps
Deviation in bps that bypasses rate limit for immediate updates


```solidity
uint16 public override deviationThresholdBps
```


### treasury
Treasury address for recovery functions


```solidity
address public treasury
```


### _sourceSnapshots
Snapshots for sources other than SOURCE_LIGHTER (which uses _snapshot for compat)


```solidity
mapping(uint8 sourceId => SlippageSnapshot) private _sourceSnapshots
```


### enabledSources
Bitmask of enabled sources: bit N = source N enabled. 0x03 = both Lighter + Hyperliquid.


```solidity
uint8 public override enabledSources
```


### minMidPrice
Absolute lower bound for an accepted midPrice (18 dec). 0 with maxMidPrice==0 = band disabled.


```solidity
uint128 public minMidPrice
```


### maxMidPrice
Absolute upper bound for an accepted midPrice (18 dec). 0 = band check disabled.


```solidity
uint128 public maxMidPrice
```


### maxMidDeviationBps
Max per-write deviation (bps) vs the source's last stored mid. 0 = deviation check disabled.


```solidity
uint16 public maxMidDeviationBps
```


### maxMidDriftBps
Maximum cumulative mid-price drift allowed during one rolling window.


```solidity
uint16 public maxMidDriftBps
```


### midDriftWindow
Rolling window for cumulative mid-price drift in seconds.


```solidity
uint32 public midDriftWindow
```


### _midDriftAnchors
Cumulative drift anchors by source id.


```solidity
mapping(uint8 sourceId => MidDriftAnchor) private _midDriftAnchors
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


### constructor

Disables initializers to prevent direct implementation contract use

Called once at deployment time by the EVM. Prevents the implementation
contract from being initialized directly (only proxy is initializable).

**Notes:**
- security: Calls _disableInitializers() to prevent re-initialization attacks

- validation: No input validation required

- state-changes: Disables all initializer functions permanently

- events: No events emitted

- errors: No errors thrown

- reentrancy: Not applicable - constructor

- access: Public - called once at deployment

- oracle: No oracle dependencies

- oz-upgrades-unsafe-allow: constructor


```solidity
constructor(TimeProvider _TIME_PROVIDER) ;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`_TIME_PROVIDER`|`TimeProvider`|Shared protocol time provider used for deterministic timestamps|


### initialize

Initialize the SlippageStorage contract

Sets up roles, rate-limit parameters, and treasury. Calls OpenZeppelin
initializers for AccessControl, Pausable, and UUPSUpgradeable.
Admin receives DEFAULT_ADMIN_ROLE, MANAGER_ROLE, EMERGENCY_ROLE, and UPGRADER_ROLE.

**Notes:**
- security: Validates admin, writer, and treasury are non-zero; enforces config bounds

- validation: Validates admin != address(0), writer != address(0), treasury != address(0),
minInterval <= MAX_UPDATE_INTERVAL, deviationThreshold <= MAX_DEVIATION_THRESHOLD

- state-changes: Grants roles, sets minUpdateInterval, deviationThresholdBps, treasury

- events: No events emitted (OpenZeppelin initializers emit no events)

- errors: Reverts with ZeroAddress if admin/writer/treasury is zero;
reverts with ConfigValueTooHigh if interval or threshold exceeds max

- reentrancy: Protected by initializer modifier (callable only once)

- access: Public - only callable once during proxy deployment

- oracle: No oracle dependencies


```solidity
function initialize(
    address admin,
    address writer,
    uint48 minInterval,
    uint16 deviationThreshold,
    address _treasury,
    uint8 initialEnabledSources
) external override initializer;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`admin`|`address`|Address receiving DEFAULT_ADMIN_ROLE and all management roles|
|`writer`|`address`|Address receiving WRITER_ROLE (the off-chain publisher service wallet)|
|`minInterval`|`uint48`|Minimum seconds between successive writes (0..MAX_UPDATE_INTERVAL)|
|`deviationThreshold`|`uint16`|Deviation in bps that bypasses rate limit (0..MAX_DEVIATION_THRESHOLD)|
|`_treasury`|`address`|Treasury address for token/ETH recovery|
|`initialEnabledSources`|`uint8`|Bitmask of initially enabled sources (0x01=Lighter, 0x02=Hyperliquid, 0x03=both)|


### updateSlippage

Publish a new slippage snapshot on-chain

Rate-limited: if within minUpdateInterval since last update, only allows
the write when |newWorstCaseBps - lastWorstCaseBps| > deviationThresholdBps.
First update always succeeds (timestamp == 0 means no prior data).
Packs all fields into a single SlippageSnapshot struct for efficient storage.

**Notes:**
- security: Requires WRITER_ROLE; blocked when paused; rate-limited by minUpdateInterval

- validation: Checks elapsed time since last update; if within interval, validates
|worstCaseBps - lastWorstCaseBps| > deviationThresholdBps

- state-changes: Overwrites _snapshot with new values, timestamp, and block number

- events: Emits SlippageUpdated(midPrice, worstCaseBps, spreadBps, depthEur, timestamp)

- errors: Reverts with RateLimitTooHigh if within interval and deviation is below threshold

- reentrancy: Not protected - no external calls made during execution

- access: Restricted to WRITER_ROLE; blocked when contract is paused

- oracle: No on-chain oracle dependency; data is pushed by the off-chain Slippage Monitor


```solidity
function updateSlippage(
    uint128 midPrice,
    uint128 depthEur,
    uint16 worstCaseBps,
    uint16 spreadBps,
    uint16[5] calldata bucketBps
) external override onlyRole(WRITER_ROLE) whenNotPaused;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`midPrice`|`uint128`|EUR/USD mid price (18 decimals)|
|`depthEur`|`uint128`|Total ask depth in EUR (18 decimals)|
|`worstCaseBps`|`uint16`|Worst-case slippage across buckets (bps)|
|`spreadBps`|`uint16`|Bid-ask spread (bps)|
|`bucketBps`|`uint16[5]`|Per-size slippage in bps, fixed order: [10k, 50k, 100k, 250k, 1M]|


### updateSlippageBatch

Publish slippage snapshots for multiple sources in a single transaction

Sources disabled in enabledSources bitmask are silently skipped (no revert).
Rate-limited per source independently: within-interval updates are skipped
unless |diff| > deviationThresholdBps. Lighter source (sourceId=0) writes to
the legacy _snapshot slot for backward compatibility with getSlippage().

**Notes:**
- security: Requires WRITER_ROLE; blocked when paused

- validation: Per-source rate limit: skips (does not revert) if within interval and deviation <= threshold

- state-changes: Writes each enabled source's snapshot; Lighter updates _snapshot for backward compat

- events: Emits SlippageSourceUpdated for each source actually written

- errors: No explicit reverts for rate-limited or disabled sources (silently skipped)

- reentrancy: Not protected - no external calls made during execution

- oracle: No on-chain oracle dependency; data is pushed by the off-chain Slippage Monitor

- access: Restricted to WRITER_ROLE; blocked when contract is paused


```solidity
function updateSlippageBatch(SourceUpdate[] calldata updates)
    external
    override
    onlyRole(WRITER_ROLE)
    whenNotPaused;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`updates`|`SourceUpdate[]`|Array of per-source snapshot inputs|


### setEnabledSources

Update the minimum interval between successive slippage writes

Update the bitmask of sources enabled for storage in updateSlippageBatch

Allows the manager to tighten or relax the rate limit. Setting to 0
effectively disables the rate limit; MAX_UPDATE_INTERVAL caps it at 1 hour.

Bit 0 = SOURCE_LIGHTER, Bit 1 = SOURCE_HYPERLIQUID.
0x03 enables both. Disabled sources are silently skipped in batch writes without reverting.

**Notes:**
- security: Requires MANAGER_ROLE; enforces upper bound MAX_UPDATE_INTERVAL

- validation: Validates newInterval <= MAX_UPDATE_INTERVAL

- state-changes: Updates minUpdateInterval state variable

- events: Emits ConfigUpdated("minUpdateInterval", oldValue, newValue)

- errors: Reverts with ConfigValueTooHigh if newInterval > MAX_UPDATE_INTERVAL

- reentrancy: Not protected - no external calls made

- access: Restricted to MANAGER_ROLE

- oracle: No oracle dependencies

- security: Requires MANAGER_ROLE

- validation: No additional validation; all uint8 values accepted

- state-changes: Updates enabledSources state variable

- events: Emits EnabledSourcesUpdated(oldMask, newMask)

- errors: No errors thrown

- reentrancy: Not protected - no external calls made

- oracle: No oracle dependencies

- access: Restricted to MANAGER_ROLE


```solidity
function setEnabledSources(uint8 mask) external override onlyRole(MANAGER_ROLE);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`mask`|`uint8`|New bitmask (0x01=Lighter only, 0x02=Hyperliquid only, 0x03=both)|


### setMinUpdateInterval

Update the minimum interval between successive slippage writes

Allows the manager to tighten or relax the rate limit. Setting to 0
effectively disables the rate limit; MAX_UPDATE_INTERVAL caps it at 1 hour.

**Notes:**
- security: Requires MANAGER_ROLE; enforces upper bound MAX_UPDATE_INTERVAL

- validation: Validates newInterval <= MAX_UPDATE_INTERVAL

- state-changes: Updates minUpdateInterval state variable

- events: Emits ConfigUpdated("minUpdateInterval", oldValue, newValue)

- errors: Reverts with ConfigValueTooHigh if newInterval > MAX_UPDATE_INTERVAL

- reentrancy: Not protected - no external calls made

- oracle: No oracle dependencies

- access: Restricted to MANAGER_ROLE


```solidity
function setMinUpdateInterval(uint48 newInterval) external override onlyRole(MANAGER_ROLE);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`newInterval`|`uint48`|New minimum interval in seconds (0..MAX_UPDATE_INTERVAL)|


### setDeviationThreshold

Update the worst-case bps deviation threshold that bypasses the rate limit

When the absolute difference between the new worstCaseBps and the stored
worstCaseBps exceeds this threshold, the rate limit is bypassed and the
update proceeds immediately regardless of minUpdateInterval.

**Notes:**
- security: Requires MANAGER_ROLE; enforces upper bound MAX_DEVIATION_THRESHOLD (500 bps)

- validation: Validates newThreshold <= MAX_DEVIATION_THRESHOLD

- state-changes: Updates deviationThresholdBps state variable

- events: Emits ConfigUpdated("deviationThresholdBps", oldValue, newValue)

- errors: Reverts with ConfigValueTooHigh if newThreshold > MAX_DEVIATION_THRESHOLD

- reentrancy: Not protected - no external calls made

- access: Restricted to MANAGER_ROLE

- oracle: No oracle dependencies


```solidity
function setDeviationThreshold(uint16 newThreshold) external override onlyRole(MANAGER_ROLE);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`newThreshold`|`uint16`|New deviation threshold in bps (0..MAX_DEVIATION_THRESHOLD)|


### setMidPriceGuards

Configure the writer-side midPrice guards.

Set band and per-write deviation for the published EUR/USD mid. Pass
`maxMid=0` to disable the band and `devBps=0` to disable the deviation check.
Must be called after an upgrade to activate the guards (they default off).

**Notes:**
- security: Restricted to MANAGER_ROLE

- validation: Requires minMid <= maxMid when the band is enabled; devBps bounded

- state-changes: Sets minMidPrice/maxMidPrice/maxMidDeviationBps

- events: Emits ConfigUpdated for each changed field

- errors: ConfigValueTooHigh / InvalidPrice on bad bounds

- reentrancy: No external calls

- access: MANAGER_ROLE

- oracle: No oracle dependencies


```solidity
function setMidPriceGuards(uint128 minMid, uint128 maxMid, uint16 devBps) external onlyRole(MANAGER_ROLE);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`minMid`|`uint128`|Absolute lower bound (18 dec)|
|`maxMid`|`uint128`|Absolute upper bound (18 dec); 0 disables the band|
|`devBps`|`uint16`|Max per-write deviation vs the source's last mid; 0 disables it|


### setMidDriftGuard

Configures cumulative mid-price drift protection.

Applies the same rolling-window semantics to single and batch updates.

**Notes:**
- security: Restricted to MANAGER_ROLE and bounded by protocol limits.

- validation: Zero disables the guard; nonzero windows must be within one hour.

- state-changes: Updates cumulative drift configuration.

- events: Emits ConfigUpdated for both values.

- errors: Reverts with ConfigValueTooHigh for invalid values.

- reentrancy: No external calls.

- access: MANAGER_ROLE.

- oracle: No oracle dependencies.


```solidity
function setMidDriftGuard(uint16 maxDriftBps, uint32 windowSeconds) external onlyRole(MANAGER_ROLE);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`maxDriftBps`|`uint16`|Maximum drift from the rolling anchor in basis points.|
|`windowSeconds`|`uint32`|Rolling window in seconds.|


### _midWithinDriftGuard

Checks cumulative movement against the active rolling anchor.

Returns true when the guard is disabled or the source window has expired.

**Notes:**
- security: Limits repeated same-block and short-window price walks.

- validation: Uses checked arithmetic and source-specific anchors.

- state-changes: None.

- events: None.

- errors: None.

- reentrancy: None.

- access: Internal.

- oracle: None.


```solidity
function _midWithinDriftGuard(uint8 sourceId, uint128 lastMid, uint128 newMid, uint48 nowTs)
    internal
    view
    returns (bool);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`sourceId`|`uint8`|Price source identifier.|
|`lastMid`|`uint128`|Previously stored mid price.|
|`newMid`|`uint128`|Candidate mid price.|
|`nowTs`|`uint48`|Current timestamp.|

**Returns**

|Name|Type|Description|
|----|----|-----------|
|`<none>`|`bool`|True when cumulative drift remains within the configured bound.|


### _midWithinGuards

Whether a candidate midPrice passes the configured writer-side guards.

Returns true when guards are disabled (default). Enforces the absolute band
(when maxMidPrice != 0) and the per-write deviation vs `lastMid` (when
maxMidDeviationBps != 0 and a baseline exists).

**Notes:**
- security: Pure guard logic over configured bounds; no external calls

- validation: Band and deviation checks are each opt-in via config

- state-changes: None - view function

- events: None

- errors: None - returns a bool

- reentrancy: Not applicable - view function

- access: Internal

- oracle: No oracle dependencies


```solidity
function _midWithinGuards(uint128 lastMid, uint128 newMid) internal view returns (bool);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`lastMid`|`uint128`|The source's currently stored mid (0 when no baseline yet)|
|`newMid`|`uint128`|The candidate mid to validate (18 decimals)|

**Returns**

|Name|Type|Description|
|----|----|-----------|
|`<none>`|`bool`|True if the candidate is acceptable (or guards are disabled)|


### _recordMidDrift

Records a new rolling drift anchor when the current window expires.

Disabled when either drift configuration value is zero.

**Notes:**
- security: Anchors only accepted writer prices.

- validation: Ignores zero prices and disabled guards.

- state-changes: Updates the source anchor mapping.

- events: None.

- errors: None.

- reentrancy: None.

- access: Internal.

- oracle: None.


```solidity
function _recordMidDrift(uint8 sourceId, uint128 newMid, uint48 nowTs) internal;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`sourceId`|`uint8`|Price source identifier.|
|`newMid`|`uint128`|Accepted mid price.|
|`nowTs`|`uint48`|Current timestamp.|


### pause

Pause the contract, blocking all slippage updates

Once paused, updateSlippage will revert with a Paused error until unpaused.
Used in emergency scenarios (e.g. off-chain service malfunction).

**Notes:**
- security: Requires EMERGENCY_ROLE; prevents unauthorized pausing

- validation: No input validation required

- state-changes: Sets OpenZeppelin Pausable internal paused flag to true

- events: Emits Paused(account) from OpenZeppelin PausableUpgradeable

- errors: No errors thrown if already unpaused (OZ handles idempotently)

- reentrancy: Not protected - no external calls made

- access: Restricted to EMERGENCY_ROLE

- oracle: No oracle dependencies


```solidity
function pause() external override onlyRole(EMERGENCY_ROLE);
```

### unpause

Unpause the contract, resuming slippage updates

Restores normal operation after an emergency pause. The WRITER_ROLE
can immediately publish new snapshots once unpaused.

**Notes:**
- security: Requires EMERGENCY_ROLE; prevents unauthorized unpausing

- validation: No input validation required

- state-changes: Sets OpenZeppelin Pausable internal paused flag to false

- events: Emits Unpaused(account) from OpenZeppelin PausableUpgradeable

- errors: No errors thrown if already unpaused (OZ handles idempotently)

- reentrancy: Not protected - no external calls made

- access: Restricted to EMERGENCY_ROLE

- oracle: No oracle dependencies


```solidity
function unpause() external override onlyRole(EMERGENCY_ROLE);
```

### getSlippage

Get the full current slippage snapshot

Returns the entire _snapshot struct including midPrice, depthEur,
worstCaseBps, spreadBps, timestamp, blockNumber, and all bucketBps.
Returns a zero-valued struct if updateSlippage has never been called.

**Notes:**
- security: No security concerns - read-only view function

- validation: No input validation required

- state-changes: No state changes - view function

- events: No events emitted

- errors: No errors thrown

- reentrancy: Not applicable - view function

- access: Public - no restrictions

- oracle: No oracle dependencies - reads stored state only


```solidity
function getSlippage() external view override returns (SlippageSnapshot memory snapshot);
```
**Returns**

|Name|Type|Description|
|----|----|-----------|
|`snapshot`|`SlippageSnapshot`|The latest SlippageSnapshot stored on-chain|


### getBucketBps

Get per-bucket slippage in bps in canonical size order

Returns buckets in fixed order: [10k EUR, 50k EUR, 100k EUR, 250k EUR, 1M EUR].
All values are zero if updateSlippage has never been called.

**Notes:**
- security: No security concerns - read-only view function

- validation: No input validation required

- state-changes: No state changes - view function

- events: No events emitted

- errors: No errors thrown

- reentrancy: Not applicable - view function

- access: Public - no restrictions

- oracle: No oracle dependencies - reads stored state only


```solidity
function getBucketBps() external view override returns (uint16[5] memory bucketBps);
```
**Returns**

|Name|Type|Description|
|----|----|-----------|
|`bucketBps`|`uint16[5]`|Array of 5 slippage values in bps for each order size bucket|


### getSlippageAge

Get seconds elapsed since the last on-chain slippage update

Returns 0 if no update has ever been published (timestamp == 0).
Consumers can use this to assess data freshness before relying on it.

**Notes:**
- security: No security concerns - read-only view function

- validation: No input validation required

- state-changes: No state changes - view function

- events: No events emitted

- errors: No errors thrown

- reentrancy: Not applicable - view function

- access: Public - no restrictions

- oracle: No oracle dependencies - reads stored timestamp only


```solidity
function getSlippageAge() external view override returns (uint256 age);
```
**Returns**

|Name|Type|Description|
|----|----|-----------|
|`age`|`uint256`|Seconds since last updateSlippage call, or 0 if never updated|


### getSlippageBySource

Get the full slippage snapshot for a specific source

sourceId=0 (SOURCE_LIGHTER) reads from the legacy _snapshot slot.
Other sourceIds read from _sourceSnapshots mapping.
Returns a zero-valued struct if no data has been published for that source.

**Notes:**
- security: No security concerns - read-only view function

- validation: No input validation required

- state-changes: No state changes - view function

- events: No events emitted

- errors: No errors thrown

- reentrancy: Not applicable - view function

- oracle: No oracle dependencies - reads stored state only

- access: Public - no restrictions


```solidity
function getSlippageBySource(uint8 sourceId) external view override returns (SlippageSnapshot memory snapshot);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`sourceId`|`uint8`|Source identifier (SOURCE_LIGHTER=0, SOURCE_HYPERLIQUID=1)|

**Returns**

|Name|Type|Description|
|----|----|-----------|
|`snapshot`|`SlippageSnapshot`|The latest SlippageSnapshot for the given source|


### getSlippageAgeBySource

Get seconds elapsed since the last on-chain update for a specific source

Returns 0 if no update has ever been published for the source (timestamp == 0).

**Notes:**
- security: No security concerns - read-only view function

- validation: No input validation required

- state-changes: No state changes - view function

- events: No events emitted

- errors: No errors thrown

- reentrancy: Not applicable - view function

- oracle: No oracle dependencies - reads stored timestamp only

- access: Public - no restrictions


```solidity
function getSlippageAgeBySource(uint8 sourceId) external view override returns (uint256 age);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`sourceId`|`uint8`|Source identifier (SOURCE_LIGHTER=0, SOURCE_HYPERLIQUID=1)|

**Returns**

|Name|Type|Description|
|----|----|-----------|
|`age`|`uint256`|Seconds since last update for that source, or 0 if never updated|


### recoverToken

Recover ERC20 tokens accidentally sent to this contract

Transfers the specified token amount to the treasury address using
TreasuryRecoveryLibrary. Use to rescue tokens that were mistakenly sent.

**Notes:**
- security: Requires DEFAULT_ADMIN_ROLE; prevents unauthorized token withdrawals

- validation: Implicitly validates via SafeERC20 transfer

- state-changes: No internal state changes; transfers token balance externally

- events: No events emitted from this contract

- errors: Reverts if transfer fails (SafeERC20 revert)

- reentrancy: Not protected - external ERC20 call; admin-only mitigates risk

- access: Restricted to DEFAULT_ADMIN_ROLE

- oracle: No oracle dependencies


```solidity
function recoverToken(address token, uint256 amount) external override onlyRole(DEFAULT_ADMIN_ROLE);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`token`|`address`|ERC20 token contract address to recover|
|`amount`|`uint256`|Amount of tokens to transfer to treasury (token decimals)|


### recoverETH

Recover ETH accidentally sent to this contract

Transfers the entire ETH balance to the treasury address using
TreasuryRecoveryLibrary. The receive() function allows ETH to accumulate.

**Notes:**
- security: Requires DEFAULT_ADMIN_ROLE; prevents unauthorized ETH withdrawals

- validation: No input validation required; uses address(this).balance

- state-changes: No internal state changes; transfers ETH balance externally

- events: Emits ETHRecovered(treasury, amount)

- errors: Reverts if ETH transfer fails

- reentrancy: Not protected - external ETH transfer; admin-only mitigates risk

- access: Restricted to DEFAULT_ADMIN_ROLE

- oracle: No oracle dependencies


```solidity
function recoverETH() external override onlyRole(DEFAULT_ADMIN_ROLE);
```

### updateTreasury

Update the treasury address used for token/ETH recovery

The treasury is the destination for recoverToken and recoverETH calls.
Must be a non-zero address to prevent accidental loss of recovered funds.

**Notes:**
- security: Requires DEFAULT_ADMIN_ROLE; validates non-zero address

- validation: Validates _treasury != address(0) via CommonValidationLibrary

- state-changes: Updates the treasury state variable

- events: Emits TreasuryUpdated(_treasury)

- errors: Reverts with ZeroAddress if _treasury is address(0)

- reentrancy: Not protected - no external calls made

- access: Restricted to DEFAULT_ADMIN_ROLE

- oracle: No oracle dependencies


```solidity
function updateTreasury(address _treasury) external onlyRole(DEFAULT_ADMIN_ROLE);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`_treasury`|`address`|New treasury address (must be non-zero)|


### _authorizeUpgrade

Authorize a UUPS proxy upgrade to a new implementation

Called internally by UUPSUpgradeable.upgradeTo/upgradeToAndCall.
Validates the new implementation address is non-zero before authorizing.

**Notes:**
- security: Requires UPGRADER_ROLE; validates newImplementation is non-zero

- validation: Validates newImplementation != address(0)

- state-changes: No state changes in this function (upgrade handled by UUPS base)

- events: No events emitted from this function

- errors: Reverts with ZeroAddress if newImplementation is address(0)

- reentrancy: Not protected - internal function; called within upgrade transaction

- access: Restricted to UPGRADER_ROLE

- oracle: No oracle dependencies


```solidity
function _authorizeUpgrade(address newImplementation) internal view override onlyRole(UPGRADER_ROLE);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`newImplementation`|`address`|Address of the new implementation contract|


### receive

Accept ETH sent directly to the contract

Allows the contract to receive ETH so that recoverETH can retrieve it.
Used primarily for recovery testing to simulate accidental ETH deposits.

**Notes:**
- security: No restrictions - any address can send ETH; admin can recover via recoverETH

- validation: No input validation required

- state-changes: No state changes - ETH balance increases implicitly

- events: No events emitted

- errors: No errors thrown

- reentrancy: Not applicable - receive function

- access: Public - no restrictions

- oracle: No oracle dependencies


```solidity
receive() external payable;
```

## Structs
### MidDriftAnchor
Per-source cumulative drift anchor.


```solidity
struct MidDriftAnchor {
    uint128 anchorMid;
    uint48 windowStart;
}
```
