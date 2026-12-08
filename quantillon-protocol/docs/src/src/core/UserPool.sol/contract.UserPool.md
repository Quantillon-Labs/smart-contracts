# UserPool
[Git Source](https://github.com/Quantillon-Labs/smart-contracts/blob/083874330beb67c980851f48832ef5faa68973d3/src/core/UserPool.sol)

**Inherits:**
Initializable, ReentrancyGuardUpgradeable, AccessControlUpgradeable, PausableUpgradeable, [SecureUpgradeable](/src/core/SecureUpgradeable.sol/abstract.SecureUpgradeable.md), [IVersioned](/src/interfaces/IVersioned.sol/interface.IVersioned.md)

**Title:**
UserPool

**Author:**
Quantillon Protocol - Nicolas Bellengé - @chewbaccoin

Manages QEURO user deposits, staking, and yield distribution

Main characteristics:
- User deposit and withdrawal management
- QEURO staking mechanism with rewards
- Yield distribution system
- Fee structure for protocol sustainability
- Emergency pause mechanism for crisis situations
- Upgradeable via UUPS pattern

Deposit mechanics:
- Users deposit USDC to receive QEURO
- QEURO is minted based on current EUR/USD exchange rate
- Deposit fees charged for protocol revenue
- Deposits are tracked per user for analytics

Staking mechanics:
- Users can stake their QEURO for additional rewards
- Staking APY provides yield on staked QEURO
- Unstaking has a cooldown period to prevent abuse
- Rewards are distributed based on staking duration and amount

Withdrawal mechanics:
- Users can withdraw their QEURO back to USDC
- Withdrawal fees charged for protocol revenue
- Withdrawals are processed based on current EUR/USD rate
- Staked QEURO must be unstaked before withdrawal

Yield distribution:
- Yield is distributed to stakers based on their stake amount
- Performance fees charged on yield distributions
- Yield sources include protocol fees and yield shift mechanisms
- Real-time yield tracking and distribution

Fee structure:
- Deposit fees for creating QEURO from USDC
- Withdrawal fees for converting QEURO back to USDC
- Performance fees on yield distributions
- Dynamic fee adjustment based on market conditions

Security features:
- Role-based access control for all critical operations
- Reentrancy protection for all external calls
- Emergency pause mechanism for crisis situations
- Upgradeable architecture for future improvements
- Secure deposit and withdrawal management
- Staking cooldown mechanisms
- Batch size limits to prevent DoS attacks
- Gas optimization through storage read caching

Integration points:
- QEURO token for minting and burning
- USDC for deposits and withdrawals
- QuantillonVault for QEURO minting/burning
- Yield shift mechanism for yield management
- Vault math library for calculations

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
Role for emergency operations (pause, emergency withdrawals)

keccak256 hash avoids role collisions with other contracts

Should be assigned to emergency multisig


```solidity
bytes32 public constant EMERGENCY_ROLE = keccak256("EMERGENCY_ROLE")
```


### TIME_PROVIDER
TimeProvider contract for centralized time management

Used to replace direct block.timestamp usage for testability and consistency


```solidity
TimeProvider public immutable TIME_PROVIDER
```


### MAX_REWARD_PERIOD

```solidity
uint256 public constant MAX_REWARD_PERIOD = 365 days
```


### MAX_BATCH_SIZE
Maximum batch size for deposit operations to prevent DoS

Prevents out-of-gas attacks through large arrays


```solidity
uint256 public constant MAX_BATCH_SIZE = 100
```


### MAX_REWARD_BATCH_SIZE
Maximum batch size for reward claim operations to prevent DoS

Prevents out-of-gas attacks through large user arrays


```solidity
uint256 public constant MAX_REWARD_BATCH_SIZE = 50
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
USDC token contract for deposits and withdrawals

Used for all USDC deposits and withdrawals

Should be the official USDC contract on the target network


```solidity
IERC20 public usdc
```


### _flashLoanBalanceBefore
USDC balance before flash loan check (used by flashLoanProtection modifier)


```solidity
uint256 private _flashLoanBalanceBefore
```


### vault
Main Quantillon vault for QEURO operations

Used for QEURO minting and burning operations

Should be the official QuantillonVault contract


```solidity
IQuantillonVault public vault
```


### oracle
Oracle for EUR/USD price feeds (Chainlink or Stork via router)

Used for converting QEURO supply to USDC equivalent in analytics


```solidity
IOracle public oracle
```


### yieldShift
Yield shift mechanism for yield management

Handles yield distribution and management

Used for yield calculations and distributions


```solidity
IYieldShift public yieldShift
```


### treasury
Treasury address for ETH recovery

SECURITY: Only this address can receive ETH from recoverETH function


```solidity
address public treasury
```


### stakingAPY
Staking APY in basis points

Example: 500 = 5% staking APY

Used for calculating staking rewards


```solidity
uint256 public stakingAPY
```


### depositAPY
Base deposit APY in basis points

Example: 200 = 2% base deposit APY

Used for calculating deposit rewards


```solidity
uint256 public depositAPY
```


### minStakeAmount
Minimum amount required for staking (in QEURO)

Example: 100 * 1e18 = 100 QEURO minimum stake

Prevents dust staking and reduces gas costs


```solidity
uint256 public minStakeAmount
```


### unstakingCooldown
Cooldown period for unstaking (in seconds)

Example: 7 days = 604,800 seconds

Prevents rapid staking/unstaking cycles


```solidity
uint256 public unstakingCooldown
```


### performanceFee
Fee charged on yield distributions (in basis points)

Example: 1000 = 10% performance fee on staking rewards

Revenue source for the protocol


```solidity
uint256 public performanceFee
```


### totalStakes
Total QEURO staked across all users

Sum of all staked QEURO amounts

Used for yield distribution calculations


```solidity
uint256 public totalStakes
```


### totalUsers
Number of unique users who have deposited

Count of unique addresses that have made deposits

Used for protocol analytics and governance


```solidity
uint256 public totalUsers
```


### userInfo
User information by address

Maps user addresses to their detailed information

Used to track user deposits, stakes, and rewards


```solidity
mapping(address => UserInfo) public userInfo
```


### hasDeposited
Whether a user has ever deposited

Maps user addresses to their deposit status

Used to track unique users and prevent double counting


```solidity
mapping(address => bool) public hasDeposited
```


### accumulatedYieldPerShare
Accumulated yield per staked QEURO share

Used for calculating user rewards based on their stake amount

Increases over time as yield is distributed


```solidity
uint256 public accumulatedYieldPerShare
```


### lastYieldDistribution
Timestamp of last yield distribution

Used to track when yield was last distributed

Used for yield calculation intervals


```solidity
uint256 public lastYieldDistribution
```


### totalYieldDistributed
Total yield distributed to users

Sum of all yield distributed to users

Used for protocol analytics and governance


```solidity
uint256 public totalYieldDistributed
```


### totalUserDeposits
Total USDC deposits across all users (in USDC decimals - 6)

Tracks the sum of all USDC deposits made by users

Used for protocol analytics and collateralization calculations


```solidity
uint256 public totalUserDeposits
```


### totalUserWithdrawals
Total QEURO withdrawals across all users (in QEURO decimals - 18)

Tracks the sum of all QEURO withdrawals made by users

Used for protocol analytics and supply tracking


```solidity
uint256 public totalUserWithdrawals
```


### userDeposits
User deposit tracking with oracle ratios

Maps user addresses to their deposit history with oracle ratios

Used for detailed analytics and audit trails


```solidity
mapping(address => UserDepositInfo[]) public userDeposits
```


### userWithdrawals
User withdrawal tracking with oracle ratios

Maps user addresses to their withdrawal history with oracle ratios

Used for detailed analytics and audit trails


```solidity
mapping(address => UserWithdrawalInfo[]) public userWithdrawals
```


### userLastRewardBlock

```solidity
mapping(address => uint256) public userLastRewardBlock
```


### pendingUsdcWithdrawals
Pending USDC withdrawals for users whose transfers failed (e.g. USDC blacklist)


```solidity
mapping(address => uint256) public pendingUsdcWithdrawals
```


### totalPendingUsdcWithdrawals
Aggregate USDC reserved for pending user withdrawals.


```solidity
uint256 public totalPendingUsdcWithdrawals
```


### pendingUsdcLiabilitiesInitialized
Whether legacy pending-withdrawal liabilities have been included in the aggregate.


```solidity
bool public pendingUsdcLiabilitiesInitialized
```


### signedRouteActive
Transaction-local guard for the quote wrapper, appended without moving existing storage.


```solidity
bool private signedRouteActive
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

Internal guard used by `onlySelf` for commit-phase helpers reached via explicit self-calls.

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

### _flashLoanProtectionBefore


```solidity
function _flashLoanProtectionBefore() private;
```

### _flashLoanProtectionAfter


```solidity
function _flashLoanProtectionAfter() private view;
```

### constructor

Constructor for UserPool contract

Sets up the time provider and disables initializers for security

**Notes:**
- security: Validates input parameters and enforces security checks

- validation: Validates input parameters and business logic constraints

- state-changes: Disables initializers

- events: No events emitted

- errors: Throws custom errors for invalid conditions

- reentrancy: No reentrancy protection needed

- access: No access restrictions

- oracle: No oracle dependencies


```solidity
constructor(TimeProvider _TIME_PROVIDER) ;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`_TIME_PROVIDER`|`TimeProvider`|TimeProvider contract for centralized time management|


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

Initializes the UserPool contract

Initializes the UserPool with all required contracts and default parameters

**Notes:**
- security: Validates input parameters and enforces security checks

- validation: Validates input parameters and business logic constraints

- state-changes: Initializes all contract state variables

- events: Emits relevant events for state changes

- errors: Throws custom errors for invalid conditions

- reentrancy: Not protected by a reentrancy guard

- access: Restricted to initializer modifier

- oracle: Requires oracle for analytics functions


```solidity
function initialize(
    address admin,
    address _qeuro,
    address _usdc,
    address _vault,
    address _oracle,
    address _yieldShift,
    address _timelock,
    address _treasury
) public initializer;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`admin`|`address`|Address that receives admin and governance roles|
|`_qeuro`|`address`|Address of the QEURO token contract|
|`_usdc`|`address`|Address of the USDC token contract|
|`_vault`|`address`|Address of the QuantillonVault contract|
|`_oracle`|`address`|Address of the Chainlink Oracle contract|
|`_yieldShift`|`address`|Address of the YieldShift contract|
|`_timelock`|`address`|Address of the timelock contract|
|`_treasury`|`address`|Address of the treasury contract|


### initializePendingUsdcLiabilitiesV2

Backfills aggregate pending USDC liabilities after an implementation upgrade.

Runs once through reinitializer(2), reserving the existing USDC balance before recovery is enabled.

**Notes:**
- security: Governance-only migration; configured-USDC recovery stays disabled until completion.

- validation: Conservatively reserves the full pre-migration USDC balance.

- state-changes: Initializes `totalPendingUsdcWithdrawals` and marks the aggregate ready.

- events: Emits initializer framework events where applicable.

- errors: Reverts when already initialized.

- reentrancy: Performs only a balance read on the configured USDC token.

- access: Restricted to GOVERNANCE_ROLE.

- oracle: No oracle dependencies.


```solidity
function initializePendingUsdcLiabilitiesV2() external onlyRole(GOVERNANCE_ROLE) reinitializer(2);
```

### _setUserPoolContractReferences

Sets core contract references after initialization to reduce stack depth

Called from initialize to avoid stack-too-deep; assigns qeuro, usdc, vault, oracle, yieldShift, treasury

**Notes:**
- security: Internal; only callable during init

- validation: Addresses set by initializer

- state-changes: Updates contract reference state

- events: None

- errors: None

- reentrancy: No external calls

- access: Internal; only from initialize

- oracle: None


```solidity
function _setUserPoolContractReferences(
    address _qeuro,
    address _usdc,
    address _vault,
    address _oracle,
    address _yieldShift,
    address _treasury
) internal;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`_qeuro`|`address`|QEURO token address|
|`_usdc`|`address`|USDC token address|
|`_vault`|`address`|QuantillonVault address|
|`_oracle`|`address`|Oracle address|
|`_yieldShift`|`address`|YieldShift address|
|`_treasury`|`address`|Treasury address|


### deposit

Deposit USDC to mint QEURO (unified single/batch function)

Handles both single deposits and batch deposits in one function

**Notes:**
- security: Validates input parameters and enforces security checks

- validation: Validates input parameters and business logic constraints

- state-changes: Updates contract state variables

- events: Emits relevant events for state changes

- errors: Throws custom errors for invalid conditions

- reentrancy: Protected by nonReentrant modifier

- access: Public access

- oracle: No oracle dependencies


```solidity
function deposit(uint256[] calldata usdcAmounts, uint256[] calldata minQeuroOuts)
    external
    nonReentrant
    whenNotPaused
    flashLoanProtection
    returns (uint256[] memory qeuroMintedAmounts);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`usdcAmounts`|`uint256[]`|Array of USDC amounts to deposit (6 decimals) - use [amount] for single|
|`minQeuroOuts`|`uint256[]`|Array of minimum QEURO amounts to receive (18 decimals) - use [amount] for single|

**Returns**

|Name|Type|Description|
|----|----|-----------|
|`qeuroMintedAmounts`|`uint256[]`|Array of QEURO amounts minted (18 decimals)|


### _validateAndTransferTokens

Internal function to validate amounts and transfer tokens (unified validation)

Unified validation and transfer function to reduce code duplication

**Notes:**
- security: Validates all amounts > 0 before transfer

- validation: Validates each amount in array is positive

- state-changes: Transfers tokens from/to msg.sender

- events: No events emitted - handled by calling function

- errors: Throws if any amount is 0

- reentrancy: Not protected - internal function only

- access: Internal function - no access restrictions

- oracle: No oracle dependencies


```solidity
function _validateAndTransferTokens(uint256[] calldata amounts, IERC20 token, bool isFromUser)
    internal
    returns (uint256 totalAmount);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`amounts`|`uint256[]`|Array of amounts to validate and transfer|
|`token`|`IERC20`|Token to transfer (usdc or qeuro)|
|`isFromUser`|`bool`|Whether to transfer from user (true) or to user (false)|

**Returns**

|Name|Type|Description|
|----|----|-----------|
|`totalAmount`|`uint256`|Total amount transferred|


### _initializeUserIfNeeded

Internal function to initialize user if needed (consolidated)

Initializes user tracking if they haven't deposited before

**Notes:**
- security: Updates hasDeposited mapping and totalUsers counter

- validation: No input validation required

- state-changes: Updates hasDeposited[msg.sender] and totalUsers

- events: No events emitted

- errors: No errors thrown

- reentrancy: Not protected - internal function only

- access: Internal function - no access restrictions

- oracle: No oracle dependencies


```solidity
function _initializeUserIfNeeded() internal;
```

### _calculateNetAmounts

Internal function to calculate net amounts after fees

Calculates net amounts by subtracting deposit fees from each USDC amount

**Notes:**
- security: Uses cached depositFee to prevent reentrancy

- validation: No input validation required - view function

- state-changes: No state changes - view function only

- events: No events emitted

- errors: No errors thrown

- reentrancy: Not applicable - view function

- access: Internal function - no access restrictions

- oracle: No oracle dependencies


```solidity
function _calculateNetAmounts(uint256[] calldata usdcAmounts)
    internal
    pure
    returns (uint256[] memory netAmounts, uint256 totalNetAmount);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`usdcAmounts`|`uint256[]`|Array of USDC amounts (6 decimals)|

**Returns**

|Name|Type|Description|
|----|----|-----------|
|`netAmounts`|`uint256[]`|Array of net amounts after fees (6 decimals)|
|`totalNetAmount`|`uint256`|Total net amount (6 decimals)|


### _processVaultMinting

Internal function to process vault minting operations

Processes vault minting operations with single vault call to avoid external calls in loop

**Notes:**
- security: Uses single approval and single vault call to minimize external calls

- validation: No input validation required - parameters pre-validated

- state-changes: Updates qeuroMintedAmounts array with minted amounts

- events: No events emitted - handled by calling function

- errors: Throws if vault.mintQEURO fails

- reentrancy: Protected by nonReentrant modifier on calling function

- access: Internal function - no access restrictions

- oracle: No oracle dependencies


```solidity
function _processVaultMinting(
    uint256[] memory netAmounts,
    uint256[] calldata minQeuroOuts,
    uint256[] memory qeuroMintedAmounts
) internal;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`netAmounts`|`uint256[]`|Array of net amounts to mint (6 decimals)|
|`minQeuroOuts`|`uint256[]`|Array of minimum QEURO outputs (18 decimals)|
|`qeuroMintedAmounts`|`uint256[]`|Array to store minted amounts (18 decimals)|


### _updateUserAndPoolState

Internal function to update user and pool state

Updates user and pool state before external calls for reentrancy protection

**Notes:**
- security: Updates state before external calls (CEI pattern)

- validation: No input validation required - parameters pre-validated

- state-changes: Updates user.depositHistory, totalDeposits

- events: No events emitted - handled by calling function

- errors: No errors thrown

- reentrancy: Not protected - internal function only

- access: Internal function - no access restrictions

- oracle: No oracle dependencies


```solidity
function _updateUserAndPoolState(
    uint256[] calldata usdcAmounts,
    uint256 /* totalNetAmount */
)
    internal;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`usdcAmounts`|`uint256[]`|Array of USDC amounts (6 decimals)|
|`<none>`|`uint256`||


### _transferQeuroAndEmitEvents

Internal function to transfer QEURO and emit events

Transfers QEURO to users and emits UserDeposit events

**Notes:**
- security: Uses SafeERC20 for secure token transfers

- validation: No input validation required - parameters pre-validated

- state-changes: Transfers QEURO tokens to msg.sender

- events: Emits UserDeposit event for each transfer

- errors: Throws if QEURO transfer fails

- reentrancy: Not protected - internal function only

- access: Internal function - no access restrictions

- oracle: No oracle dependencies


```solidity
function _transferQeuroAndEmitEvents(
    uint256[] calldata usdcAmounts,
    uint256[] memory qeuroMintedAmounts,
    uint256 currentTime
) internal;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`usdcAmounts`|`uint256[]`|Array of USDC amounts (6 decimals)|
|`qeuroMintedAmounts`|`uint256[]`|Array of minted QEURO amounts (18 decimals)|
|`currentTime`|`uint256`|Current timestamp|


### _transferQeuroAndEmitEventsCommit

Commits batched user deposit tracking and QEURO transfers

Called via explicit self-call from `_transferQeuroAndEmitEvents` after read/validation phase.

**Notes:**
- security: Restricted by `onlySelf`; executes from guarded parent flow

- validation: Assumes upstream length and amount validation

- state-changes: Appends to `userDeposits[user]`

- events: Emits `UserDeposit` and `UserDepositTracked`

- errors: Token transfer failures may revert

- reentrancy: Structured CEI split with state updates before transfers

- access: External self-call entrypoint only

- oracle: Uses pre-cached oracle ratio input


```solidity
function _transferQeuroAndEmitEventsCommit(
    address user,
    uint256[] calldata usdcAmounts,
    uint256[] calldata qeuroMintedAmounts,
    uint256 currentTime,
    uint32 oracleRatio,
    uint32 currentBlock
) external onlySelf;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`user`|`address`|Depositor receiving QEURO and tracked deposit entries|
|`usdcAmounts`|`uint256[]`|USDC amounts that backed each mint operation|
|`qeuroMintedAmounts`|`uint256[]`|QEURO amounts minted per entry|
|`currentTime`|`uint256`|Timestamp persisted for each tracked deposit|
|`oracleRatio`|`uint32`|Cached oracle ratio associated with this batch|
|`currentBlock`|`uint32`|Block number snapshot associated with this batch|


### withdraw

Withdraw USDC by burning QEURO (unified single/batch function)

Handles both single withdrawals and batch withdrawals in one function

**Notes:**
- security: Validates input parameters and enforces security checks

- validation: Validates input parameters and business logic constraints

- state-changes: Updates contract state variables

- events: Emits relevant events for state changes

- errors: Throws custom errors for invalid conditions

- reentrancy: Protected by nonReentrant modifier

- access: Public access

- oracle: No oracle dependencies


```solidity
function withdraw(uint256[] calldata qeuroAmounts, uint256[] calldata minUsdcOuts)
    external
    nonReentrant
    whenNotPaused
    returns (uint256[] memory usdcReceivedAmounts);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`qeuroAmounts`|`uint256[]`|Array of QEURO amounts to burn (18 decimals) - use [amount] for single|
|`minUsdcOuts`|`uint256[]`|Array of minimum USDC amounts to receive (6 decimals) - use [amount] for single|

**Returns**

|Name|Type|Description|
|----|----|-----------|
|`usdcReceivedAmounts`|`uint256[]`|Array of USDC amounts received (6 decimals)|


### _validateAndProcessBatchWithdrawal

Validates and processes batch withdrawal

Internal helper to reduce stack depth

**Notes:**
- security: Validates amounts and user balances to prevent over-withdrawal

- validation: Validates all amounts are positive and user has sufficient balance

- state-changes: Updates user balance and processes withdrawal calculations

- events: No events emitted - internal helper function

- errors: Throws "Amount must be positive" if any amount is zero

- reentrancy: Not protected - internal function only

- access: Internal function - no access restrictions

- oracle: No oracle dependencies


```solidity
function _validateAndProcessBatchWithdrawal(
    uint256[] calldata qeuroAmounts,
    uint256[] calldata minUsdcOuts,
    uint256[] memory usdcReceivedAmounts
) internal returns (uint32 oracleRatio, uint256 totalWithdrawn);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`qeuroAmounts`|`uint256[]`|Array of QEURO amounts to withdraw|
|`minUsdcOuts`|`uint256[]`|Array of minimum USDC amounts expected|
|`usdcReceivedAmounts`|`uint256[]`|Array to store received USDC amounts|

**Returns**

|Name|Type|Description|
|----|----|-----------|
|`oracleRatio`|`uint32`|Oracle ratio snapshot stored with withdrawal tracking entries.|
|`totalWithdrawn`|`uint256`|Total USDC withdrawn across the batch.|


### _processVaultRedemptions

Processes vault redemptions for batch withdrawal

Internal helper to reduce stack depth

OPTIMIZATION: Uses single vault call with total amounts to avoid external calls in loop

NOTE: All fees are handled by QuantillonVault, not UserPool

**Notes:**
- security: Validates vault redemption amounts and minimum outputs

- validation: Validates all amounts are positive and within limits

- state-changes: Processes vault redemptions and updates received amounts

- events: No events emitted - internal helper function

- errors: Throws validation errors if amounts are invalid

- reentrancy: Not protected - internal function only

- access: Internal function - no access restrictions

- oracle: No oracle dependencies


```solidity
function _processVaultRedemptions(
    uint256[] calldata qeuroAmounts,
    uint256[] calldata minUsdcOuts,
    uint256[] memory usdcReceivedAmounts
) internal;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`qeuroAmounts`|`uint256[]`|Array of QEURO amounts to redeem|
|`minUsdcOuts`|`uint256[]`|Array of minimum USDC amounts expected|
|`usdcReceivedAmounts`|`uint256[]`|Array to store received USDC amounts|


### _executeBatchTransfers

Executes final transfers and emits events for batch withdrawal

Internal helper to reduce stack depth

**Notes:**
- security: Executes final token transfers and emits withdrawal events

- validation: Validates all amounts are positive before transfer

- state-changes: Burns QEURO tokens and transfers USDC to user

- events: Emits Withdrawal event for each withdrawal

- errors: Throws transfer errors if token operations fail

- reentrancy: Not protected - internal function only

- access: Internal function - no access restrictions

- oracle: No oracle dependencies


```solidity
function _executeBatchTransfers(
    uint256[] calldata qeuroAmounts,
    uint256[] memory usdcReceivedAmounts,
    uint256 currentTime,
    uint32 oracleRatio,
    uint256 totalWithdrawn
) internal;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`qeuroAmounts`|`uint256[]`|Array of QEURO amounts withdrawn|
|`usdcReceivedAmounts`|`uint256[]`|Array of USDC amounts received|
|`currentTime`|`uint256`|Current timestamp for events|
|`oracleRatio`|`uint32`|Oracle ratio snapshot associated with this batch.|
|`totalWithdrawn`|`uint256`|Total USDC withdrawn across the batch.|


### _executeBatchTransfersCommit

Commits batched withdrawal tracking and settlement

Called from `_executeBatchTransfers` after calculation/read phase.

**Notes:**
- security: Restricted by `onlySelf`; executes from guarded parent flow

- validation: Assumes upstream amount validation and redemption processing

- state-changes: Appends to `userWithdrawals[user]` and increments `totalUserWithdrawals`

- events: Emits withdrawal tracking events and `WithdrawalPending` on fallback path

- errors: Settlement helper may revert and route to pending withdrawal fallback

- reentrancy: Structured CEI split with accounting before settlement interactions

- access: External self-call entrypoint only

- oracle: Uses pre-cached oracle ratio input


```solidity
function _executeBatchTransfersCommit(BatchWithdrawalCommitPayload memory payload) external onlySelf;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`payload`|`BatchWithdrawalCommitPayload`|Packed commit payload with accounting and settlement inputs|


### _settlePendingWithdrawalCommit

Settles newly queued pending USDC for a user

Called via self-call from `_executeBatchTransfersCommit`; revert is caught to keep pending balance queued

**Notes:**
- security: Restricted by `onlySelf`; called from guarded withdraw flow

- validation: Reverts on insufficient pending balance or transfer failure

- state-changes: Decrements pending balance for `user`

- events: None

- errors: Reverts on token transfer failure

- reentrancy: Follows CEI with pending update before transfer

- access: External self-call entrypoint only

- oracle: No oracle dependencies


```solidity
function _settlePendingWithdrawalCommit(address user, uint256 amount) external onlySelf;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`user`|`address`|Recipient address|
|`amount`|`uint256`|USDC amount to transfer|


### claimPendingWithdrawal

Claim USDC that could not be transferred during withdrawal (e.g. USDC blacklist)

Allows users to pull USDC that was queued in `pendingUsdcWithdrawals` after a failed transfer

**Notes:**
- security: Protected by nonReentrant and whenNotPaused; only claims caller’s own pending balance

- validation: Reverts if the caller has no pending USDC balance to claim

- state-changes: Sets `pendingUsdcWithdrawals[msg.sender]` to zero and transfers USDC to the caller

- events: Emits `PendingWithdrawalClaimed` with the claimed amount

- errors: Reverts with `InsufficientBalance` if amount is zero

- reentrancy: Protected by nonReentrant; uses SafeERC20 for token transfer

- access: Public function callable by any user for their own pending withdrawal

- oracle: No oracle dependencies


```solidity
function claimPendingWithdrawal() external nonReentrant whenNotPaused;
```

### stake

Stakes QEURO tokens (unified single/batch function)

Handles both single stakes and batch stakes in one function

**Notes:**
- security: Validates input parameters and enforces security checks

- validation: Validates input parameters and business logic constraints

- state-changes: Updates contract state variables

- events: Emits relevant events for state changes

- errors: Throws custom errors for invalid conditions

- reentrancy: Protected by nonReentrant modifier

- access: Public access

- oracle: No oracle dependencies


```solidity
function stake(uint256[] calldata qeuroAmounts) external nonReentrant whenNotPaused;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`qeuroAmounts`|`uint256[]`|Array of QEURO amounts to stake (18 decimals) - use [amount] for single|


### requestUnstake

Requests to unstake QEURO tokens (starts unstaking cooldown period)

Begins the unstaking process with a cooldown period before tokens can be withdrawn

**Notes:**
- security: Validates input parameters and enforces security checks

- validation: Validates input parameters and business logic constraints

- state-changes: Updates contract state variables

- events: Emits relevant events for state changes

- errors: Throws custom errors for invalid conditions

- reentrancy: Protected by nonReentrant modifier

- access: Public access

- oracle: No oracle dependencies


```solidity
function requestUnstake(uint256 qeuroAmount) external nonReentrant;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`qeuroAmount`|`uint256`|The amount of staked QEURO tokens to unstake (18 decimals)|


### unstake

Complete unstaking after cooldown period

This function allows users to complete their unstaking request
after the cooldown period has passed.

**Notes:**
- security: Validates input parameters and enforces security checks

- validation: Validates input parameters and business logic constraints

- state-changes: Updates contract state variables

- events: Emits relevant events for state changes

- errors: Throws custom errors for invalid conditions

- reentrancy: Protected by nonReentrant modifier

- access: Public access

- oracle: No oracle dependencies


```solidity
function unstake() external nonReentrant whenNotPaused;
```

### _updatePendingRewards

Update pending rewards for a user

This internal function calculates and updates the pending rewards
for a given user based on their staked amount and the current APY.
Uses block-based calculations to prevent timestamp manipulation.

**Notes:**
- security: Uses block-based calculations to prevent timestamp manipulation

- validation: Validates user has staked amount > 0

- state-changes: Updates user.pendingRewards, user.lastStakeTime, userLastRewardBlock

- events: No events emitted - handled by calling function

- errors: No errors thrown - safe arithmetic used

- reentrancy: Not protected - internal function only

- access: Internal function - no access restrictions

- oracle: No oracle dependencies


```solidity
function _updatePendingRewards(address user, uint256 currentTime) internal;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`user`|`address`|Address of the user to update|
|`currentTime`|`uint256`|Current timestamp for reward calculations|


### getUserInfo

Get comprehensive user information (consolidated view function)

Returns all user-related data in one call to reduce contract size

**Notes:**
- security: No security implications (view function)

- validation: No validation required

- state-changes: No state changes (view function)

- events: No events (view function)

- errors: No custom errors

- reentrancy: No external calls, safe

- access: Public (anyone can call)

- oracle: No oracle dependencies


```solidity
function getUserInfo(address user)
    external
    view
    returns (
        uint256 qeuroBalance,
        uint256 stakedAmount,
        uint256 pendingRewards,
        uint256 depositHistory,
        uint256 lastStakeTime,
        uint256 unstakeAmount,
        uint256 unstakeRequestTime
    );
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`user`|`address`|Address of the user to query|

**Returns**

|Name|Type|Description|
|----|----|-----------|
|`qeuroBalance`|`uint256`|QEURO balance of the user (18 decimals)|
|`stakedAmount`|`uint256`|Current staked amount of the user (18 decimals)|
|`pendingRewards`|`uint256`|Total pending rewards of the user (18 decimals)|
|`depositHistory`|`uint256`|Total historical deposits of the user (6 decimals)|
|`lastStakeTime`|`uint256`|Timestamp of the user's last staking action|
|`unstakeAmount`|`uint256`|Amount being unstaked (18 decimals)|
|`unstakeRequestTime`|`uint256`|Timestamp when unstaking was requested|


### getPoolTotals

Get comprehensive pool totals (consolidated view function)

Returns all pool totals in one call to reduce contract size

**Notes:**
- security: No security implications (view function)

- validation: No validation required

- state-changes: No state changes (view function)

- events: No events (view function)

- errors: No custom errors

- reentrancy: No external calls, safe

- access: Public (anyone can call)

- oracle: No oracle dependencies


```solidity
function getPoolTotals()
    external
    view
    returns (uint256 totalDeposits, uint256 totalWithdrawals, uint256 totalStakes_, uint256 totalUsers_);
```
**Returns**

|Name|Type|Description|
|----|----|-----------|
|`totalDeposits`|`uint256`|Total USDC deposits (6 decimals)|
|`totalWithdrawals`|`uint256`|Total QEURO withdrawals (18 decimals)|
|`totalStakes_`|`uint256`|Total QEURO staked (18 decimals)|
|`totalUsers_`|`uint256`|Total number of users|


### getUserDepositHistory

Get user deposit history with oracle ratios

Used for detailed analytics and audit trails

Returns complete deposit history with oracle ratios

**Notes:**
- security: No security implications (view function)

- validation: No validation required

- state-changes: No state changes (view function)

- events: No events (view function)

- errors: No custom errors

- reentrancy: No external calls, safe

- access: Public (anyone can call)

- oracle: No oracle dependencies


```solidity
function getUserDepositHistory(address user) external view returns (UserDepositInfo[] memory);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`user`|`address`|Address of the user|

**Returns**

|Name|Type|Description|
|----|----|-----------|
|`<none>`|`UserDepositInfo[]`|Array of UserDepositInfo structs containing deposit history|


### getUserWithdrawals

Get user withdrawal history with oracle ratios

Used for detailed analytics and audit trails

Returns complete withdrawal history with oracle ratios

**Notes:**
- security: No security implications (view function)

- validation: No validation required

- state-changes: No state changes (view function)

- events: No events (view function)

- errors: No custom errors

- reentrancy: No external calls, safe

- access: Public (anyone can call)

- oracle: No oracle dependencies


```solidity
function getUserWithdrawals(address user) external view returns (UserWithdrawalInfo[] memory);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`user`|`address`|Address of the user|

**Returns**

|Name|Type|Description|
|----|----|-----------|
|`<none>`|`UserWithdrawalInfo[]`|Array of UserWithdrawalInfo structs containing withdrawal history|


### _getOracleRatioScaled

Get current oracle EUR/USD ratio scaled down for compact storage

Used internally for tracking oracle ratios in deposit/withdrawal records.
Supports both 18-decimal prices (production `IOracle`) and 8-decimal
prices (legacy mocks) by normalizing to an 8-decimal representation
before scaling down by 1e6.

**Notes:**
- security: No direct security implications – read-only helper

- validation: Reverts if the underlying oracle reports an invalid price

- state-changes: No state changes – internal helper

- events: No events emitted

- errors: Reverts with `InvalidOraclePrice` if `isValid` is false

- reentrancy: No external stateful calls besides the oracle read

- access: Internal function

- oracle: Depends on `IOracle.getEurUsdPrice` for the current EUR/USD rate


```solidity
function _getOracleRatioScaled() internal returns (uint32);
```
**Returns**

|Name|Type|Description|
|----|----|-----------|
|`<none>`|`uint32`|Oracle ratio scaled to two decimals (e.g., 1.08 EUR/USD becomes 108)|


### getTotalDeposits

Get the total USDC equivalent withdrawals across all users

Get the current user pool size in USDC terms

Used for analytics and cash flow monitoring

Returns current QEURO supply converted to USDC using the read-only oracle details path.
`totalUserDeposits` is cumulative analytics state and is not a live pool-size metric.

**Notes:**
- access: Public access

- oracle: No oracle dependencies

- security: Uses validated oracle details and reverts on stale or out-of-bounds prices

- validation: Reverts if the oracle price cannot support a current TVL metric

- state-changes: No state changes - view function

- events: No events emitted

- errors: Throws InvalidOraclePrice when oracle details are stale, invalid, or zero

- reentrancy: Not applicable - view function

- access: Public access

- oracle: Requires fresh read-only EUR/USD oracle details


```solidity
function getTotalDeposits() external view returns (uint256);
```
**Returns**

|Name|Type|Description|
|----|----|-----------|
|`<none>`|`uint256`|Total withdrawals in USDC equivalent (6 decimals)|


### getTotalStakes

Get the total QEURO staked across all users

Returns the total amount of QEURO currently staked in the pool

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
function getTotalStakes() external view returns (uint256);
```
**Returns**

|Name|Type|Description|
|----|----|-----------|
|`<none>`|`uint256`|uint256 Total QEURO staked (18 decimals)|


### getPoolMetrics

Get various metrics about the user pool

Returns comprehensive pool statistics including user count, averages, and ratios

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
function getPoolMetrics()
    external
    view
    returns (uint256 totalUsers_, uint256 averageDeposit, uint256 stakingRatio, uint256 poolTVL);
```
**Returns**

|Name|Type|Description|
|----|----|-----------|
|`totalUsers_`|`uint256`|Number of unique users|
|`averageDeposit`|`uint256`|Average deposit amount per user (6 decimals)|
|`stakingRatio`|`uint256`|Ratio of total staked QEURO to total deposits (basis points)|
|`poolTVL`|`uint256`|Total value locked in the pool (6 decimals)|


### getPoolAnalytics

Get comprehensive pool analytics using QEURO total supply

Uses QEURO total supply for accurate analytics instead of misleading USDC tracking

**Notes:**
- security: No external calls except oracle, read-only function

- validation: Oracle price validation with fallback to zero

- state-changes: No state changes, view-like function

- events: No events emitted

- errors: No custom errors, handles oracle failures gracefully

- reentrancy: No reentrancy risk, read-only operations

- access: Public access

- oracle: Requires fresh oracle price data for USDC equivalent


```solidity
function getPoolAnalytics()
    external
    returns (
        uint256 currentQeuroSupply,
        uint256 usdcEquivalentAtCurrentRate,
        uint256 totalUsers_,
        uint256 totalStakes_
    );
```
**Returns**

|Name|Type|Description|
|----|----|-----------|
|`currentQeuroSupply`|`uint256`|Current QEURO total supply (net minted QEURO)|
|`usdcEquivalentAtCurrentRate`|`uint256`|Current USDC equivalent of QEURO supply|
|`totalUsers_`|`uint256`|Total number of users|
|`totalStakes_`|`uint256`|Total QEURO staked|


### getPoolConfiguration

Get comprehensive pool configuration (consolidated view function)

Returns all pool configuration parameters in one call to reduce contract size

NOTE: Mint/redemption fees are handled by QuantillonVault, not UserPool

**Notes:**
- security: No security implications (view function)

- validation: No validation required

- state-changes: No state changes (view function)

- events: No events (view function)

- errors: No custom errors

- reentrancy: No external calls, safe

- access: Public (anyone can call)

- oracle: No oracle dependencies


```solidity
function getPoolConfiguration()
    external
    view
    returns (
        uint256 stakingAPY_,
        uint256 depositAPY_,
        uint256 minStakeAmount_,
        uint256 unstakingCooldown_,
        uint256 performanceFee_
    );
```
**Returns**

|Name|Type|Description|
|----|----|-----------|
|`stakingAPY_`|`uint256`|Current staking APY in basis points|
|`depositAPY_`|`uint256`|Current deposit APY in basis points|
|`minStakeAmount_`|`uint256`|Current minimum stake amount (18 decimals)|
|`unstakingCooldown_`|`uint256`|Current unstaking cooldown period (seconds)|
|`performanceFee_`|`uint256`|Current performance fee on staking rewards (basis points)|


### calculateProjectedRewards

Calculate projected rewards for a given QEURO amount and duration

Calculates the expected rewards for staking a specific amount for a given duration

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
function calculateProjectedRewards(uint256 qeuroAmount, uint256 duration) external view returns (uint256);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`qeuroAmount`|`uint256`|Amount of QEURO to calculate rewards for (18 decimals)|
|`duration`|`uint256`|Duration in seconds|

**Returns**

|Name|Type|Description|
|----|----|-----------|
|`<none>`|`uint256`|uint256 Calculated rewards (18 decimals)|


### updateStakingParameters

Update the parameters for staking (APY, min stake, cooldown)

This function is restricted to governance roles.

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
function updateStakingParameters(uint256 newStakingAPY, uint256 newMinStakeAmount, uint256 newUnstakingCooldown)
    external
    onlyRole(GOVERNANCE_ROLE);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`newStakingAPY`|`uint256`|New Staking APY in basis points|
|`newMinStakeAmount`|`uint256`|New Minimum stake amount (18 decimals)|
|`newUnstakingCooldown`|`uint256`|New unstaking cooldown period (seconds)|


### setPerformanceFee

Set the performance fee for staking rewards

This function is restricted to governance roles.

NOTE: Mint/redemption fees are set in QuantillonVault, not UserPool

**Notes:**
- security: Validates input parameters and enforces security checks

- validation: Validates performanceFee <= 2000 bps (20%)

- state-changes: Updates performanceFee state variable

- events: None

- errors: Reverts if fee exceeds maximum allowed

- reentrancy: Not applicable

- access: Restricted to GOVERNANCE_ROLE

- oracle: Not applicable


```solidity
function setPerformanceFee(uint256 _performanceFee) external onlyRole(GOVERNANCE_ROLE);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`_performanceFee`|`uint256`|New performance fee on staking rewards in basis points|


### updateYieldShift

Updates the YieldShift contract address

Governance-only setter for phased deployment wiring

**Notes:**
- security: Restricted to governance; validates non-zero address

- validation: Ensures `_yieldShift` is not the zero address

- state-changes: Updates the `yieldShift` integration reference

- events: None

- errors: Reverts with "token" validation error on zero address

- reentrancy: Not applicable

- access: Restricted to GOVERNANCE_ROLE

- oracle: Not applicable


```solidity
function updateYieldShift(address _yieldShift) external onlyRole(GOVERNANCE_ROLE);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`_yieldShift`|`address`|New YieldShift contract address|


### emergencyUnstake

Emergency unstake for a specific user (restricted to emergency roles)

Forcibly unstakes a user’s full staked balance and sends it to the specified recipient

**Notes:**
- security: Restricted to EMERGENCY_ROLE to prevent arbitrary unstaking

- validation: If `recipient` is address(0) it is automatically replaced with `user`

- state-changes: Sets `userdata.stakedAmount` to zero and decreases `totalStakes` by the unstaked amount

- events: Emits no specific event; external monitoring should rely on QEURO transfers

- errors: No custom errors; function is a best-effort emergency escape hatch

- reentrancy: Protected by onlyRole but not nonReentrant; single SafeERC20 transfer at the end

- access: Restricted to EMERGENCY_ROLE

- oracle: No oracle dependencies


```solidity
function emergencyUnstake(address user, address recipient) external onlyRole(EMERGENCY_ROLE);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`user`|`address`|Address of the user whose staked QEURO will be unstaked|
|`recipient`|`address`|Address that will receive the unstaked QEURO (defaults to `user` when zero)|


### pause

Pause the user pool (restricted to emergency roles)

This function is used to pause critical operations in case of
a protocol-wide emergency or vulnerability.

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

Unpause the user pool (restricted to emergency roles)

This function is used to re-enable critical operations after
an emergency pause.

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

### isPoolActive

Check if the user pool is currently active (not paused)

Returns the current pause status of the pool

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
function isPoolActive() external view returns (bool);
```
**Returns**

|Name|Type|Description|
|----|----|-----------|
|`<none>`|`bool`|bool True if the pool is active, false otherwise|


### recoverToken

Recover accidentally sent tokens to treasury only

Recovers accidentally sent ERC20 tokens to the treasury address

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
function recoverToken(address token, uint256 amount) external onlyRole(DEFAULT_ADMIN_ROLE);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`token`|`address`|Token address to recover|
|`amount`|`uint256`|Amount to recover|


### recoverETH

Recover ETH to treasury address only

SECURITY: Restricted to treasury to prevent arbitrary ETH transfers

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


## Events
### UserDeposit
Emitted when a user deposits USDC and receives QEURO

Indexed parameters allow efficient filtering of events


```solidity
event UserDeposit(address indexed user, uint256 usdcAmount, uint256 qeuroMinted, uint256 timestamp);
```

**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`user`|`address`|Address of the user who deposited|
|`usdcAmount`|`uint256`|Amount of USDC deposited (6 decimals)|
|`qeuroMinted`|`uint256`|Amount of QEURO minted (18 decimals)|
|`timestamp`|`uint256`|Timestamp of the deposit|

### UserWithdrawal
Emitted when a user withdraws QEURO and receives USDC

Indexed parameters allow efficient filtering of events


```solidity
event UserWithdrawal(address indexed user, uint256 qeuroBurned, uint256 usdcReceived, uint256 timestamp);
```

**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`user`|`address`|Address of the user who withdrew|
|`qeuroBurned`|`uint256`|Amount of QEURO burned (18 decimals)|
|`usdcReceived`|`uint256`|Amount of USDC received (6 decimals)|
|`timestamp`|`uint256`|Timestamp of the withdrawal|

### UserDepositTracked
Emitted when a user deposit is tracked with oracle ratio


```solidity
event UserDepositTracked(
    address indexed user,
    uint256 usdcAmount,
    uint256 qeuroReceived,
    uint256 oracleRatio,
    uint256 timestamp,
    uint256 blockNumber
);
```

**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`user`|`address`|Address of the user who deposited|
|`usdcAmount`|`uint256`|USDC amount deposited (6 decimals)|
|`qeuroReceived`|`uint256`|QEURO amount received (18 decimals)|
|`oracleRatio`|`uint256`|Oracle ratio at time of deposit (scaled by 1e6)|
|`timestamp`|`uint256`|Block timestamp when deposit was made|
|`blockNumber`|`uint256`|Block number when deposit was made|

### UserWithdrawalTracked
Emitted when a user withdrawal is tracked with oracle ratio


```solidity
event UserWithdrawalTracked(
    address indexed user,
    uint256 qeuroAmount,
    uint256 usdcReceived,
    uint256 oracleRatio,
    uint256 timestamp,
    uint256 blockNumber
);
```

**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`user`|`address`|Address of the user who withdrew|
|`qeuroAmount`|`uint256`|QEURO amount withdrawn (18 decimals)|
|`usdcReceived`|`uint256`|USDC amount received (6 decimals)|
|`oracleRatio`|`uint256`|Oracle ratio at time of withdrawal (scaled by 1e6)|
|`timestamp`|`uint256`|Block timestamp when withdrawal was made|
|`blockNumber`|`uint256`|Block number when withdrawal was made|

### WithdrawalPending
Emitted when a USDC transfer to a user fails (e.g. USDC blacklist) and is queued


```solidity
event WithdrawalPending(address indexed user, uint256 amount);
```

### PendingWithdrawalClaimed
Emitted when a user claims their pending USDC withdrawal


```solidity
event PendingWithdrawalClaimed(address indexed user, uint256 amount);
```

### QEUROStaked
Emitted when a user stakes QEURO

Indexed parameters allow efficient filtering of events


```solidity
event QEUROStaked(address indexed user, uint256 qeuroAmount, uint256 timestamp);
```

**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`user`|`address`|Address of the user who staked|
|`qeuroAmount`|`uint256`|Amount of QEURO staked (18 decimals)|
|`timestamp`|`uint256`|Timestamp of the staking action|

### QEUROUnstaked
Emitted when a user unstakes QEURO

Indexed parameters allow efficient filtering of events


```solidity
event QEUROUnstaked(address indexed user, uint256 qeuroAmount, uint256 timestamp);
```

**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`user`|`address`|Address of the user who unstaked|
|`qeuroAmount`|`uint256`|Amount of QEURO unstaked (18 decimals)|
|`timestamp`|`uint256`|Timestamp of the unstaking action|

### PoolParameterUpdated
Emitted when pool parameters are updated

OPTIMIZED: Indexed parameter name for efficient filtering by parameter type


```solidity
event PoolParameterUpdated(string indexed parameter, uint256 oldValue, uint256 newValue);
```

**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`parameter`|`string`|Name of the parameter updated|
|`oldValue`|`uint256`|Original value of the parameter|
|`newValue`|`uint256`|New value of the parameter|

### ETHRecovered
Emitted when ETH is recovered to the treasury


```solidity
event ETHRecovered(address indexed to, uint256 indexed amount);
```

**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`to`|`address`|Recipient address|
|`amount`|`uint256`|Amount of ETH recovered|

## Structs
### UserInfo
User information data structure

Stores all information about a user's deposits, stakes, and rewards

Used for user management and reward calculations

OPTIMIZED: Timestamps and amounts packed for gas efficiency


```solidity
struct UserInfo {
    uint128 qeuroBalance; // QEURO balance from deposits (18 decimals, max ~340B)
    uint128 stakedAmount; // QEURO amount currently staked (18 decimals, max ~340B)
    uint128 pendingRewards; // Pending staking rewards in QEURO (18 decimals, max ~340B)
    uint128 unstakeAmount; // Amount being unstaked (18 decimals, max ~340B)
    uint96 depositHistory; // Total historical deposits in USDC (6 decimals, max ~79B USDC)
    uint64 lastStakeTime; // Timestamp of last staking action (until year 2554)
    uint64 unstakeRequestTime; // Timestamp when unstaking was requested (until year 2554)
}
```

### UserDepositInfo
User deposit information with oracle ratio tracking

Stores individual deposit records with oracle ratios for detailed analytics

Used for audit trails and historical analysis


```solidity
struct UserDepositInfo {
    uint128 usdcAmount; // USDC amount deposited (6 decimals, max ~340B USDC)
    uint128 qeuroReceived; // QEURO amount received (18 decimals, max ~340B QEURO)
    uint64 timestamp; // Block timestamp when deposit was made (until year 2554)
    uint32 oracleRatio; // Oracle ratio at time of deposit (scaled by 1e6, max ~4.2B)
    uint32 blockNumber; // Block number when deposit was made (until year 2106)
}
```

### UserWithdrawalInfo
User withdrawal information with oracle ratio tracking

Stores individual withdrawal records with oracle ratios for detailed analytics

Used for audit trails and historical analysis


```solidity
struct UserWithdrawalInfo {
    uint128 qeuroAmount; // QEURO amount withdrawn (18 decimals, max ~340B QEURO)
    uint128 usdcReceived; // USDC amount received (6 decimals, max ~340B USDC)
    uint64 timestamp; // Block timestamp when withdrawal was made (until year 2554)
    uint32 oracleRatio; // Oracle ratio at time of withdrawal (scaled by 1e6, max ~4.2B)
    uint32 blockNumber; // Block number when withdrawal was made (until year 2106)
}
```

### BatchWithdrawalCommitPayload
Packed payload used to commit batch withdrawal accounting and settlement.


```solidity
struct BatchWithdrawalCommitPayload {
    address user;
    uint256[] qeuroAmounts;
    uint256[] usdcReceivedAmounts;
    uint256 currentTime;
    uint32 oracleRatio;
    uint32 currentBlock;
    uint256 totalWithdrawn;
}
```
