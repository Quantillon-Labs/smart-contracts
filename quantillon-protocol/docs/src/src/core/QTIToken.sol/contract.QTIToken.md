# QTIToken
[Git Source](https://github.com/Quantillon-Labs/smart-contracts/blob/083874330beb67c980851f48832ef5faa68973d3/src/core/QTIToken.sol)

**Inherits:**
Initializable, ERC20Upgradeable, AccessControlUpgradeable, PausableUpgradeable, ReentrancyGuardUpgradeable, [SecureUpgradeable](/src/core/SecureUpgradeable.sol/abstract.SecureUpgradeable.md), [IVersioned](/src/interfaces/IVersioned.sol/interface.IVersioned.md)

**Title:**
QTIToken

**Author:**
Quantillon Protocol - Nicolas Bellengé - @chewbaccoin

Governance token for Quantillon Protocol with vote-escrow mechanics

Main characteristics:
- Standard ERC20 with 18 decimals
- Vote-escrow (ve) mechanics for governance power
- Progressive decentralization through governance
- Emergency pause mechanism for crisis situations
- Upgradeable via UUPS pattern
- Fixed supply cap for tokenomics
- Governance proposal and voting system
- Lock-based voting power calculation

Vote-escrow mechanics:
- Users can lock QTI tokens for governance power
- Longer locks = higher voting power (up to 4x multiplier)
- Minimum lock: 7 days, Maximum lock: 365 days (1 year)
- Voting power decreases linearly over time
- Locked tokens cannot be transferred until unlock

Governance features:
- Proposal creation with minimum threshold
- Voting period with configurable duration
- Vote counting and execution
- Proposal cancellation and emergency actions

Security features:
- Role-based access control for all critical operations
- Emergency pause mechanism for crisis situations
- Upgradeable architecture for future improvements
- Secure vote-escrow mechanics
- Proposal execution safeguards

Tokenomics:
- Total supply: 100,000,000 QTI (fixed cap)
- Initial distribution: Through protocol mechanisms
- Decimals: 18 (standard for ERC20 tokens)
- Governance power: Based on locked amount and duration

**Note:**
security-contact: team@quantillon.money


## Constants
### GOVERNANCE_ROLE
Role for governance operations (proposal creation, execution)

keccak256 hash avoids role collisions with other contracts

Should be assigned to governance multisig or DAO


```solidity
bytes32 public constant GOVERNANCE_ROLE = keccak256("GOVERNANCE_ROLE")
```


### EMERGENCY_ROLE
Role for emergency operations (pause, emergency proposals)

keccak256 hash avoids role collisions with other contracts

Should be assigned to emergency multisig


```solidity
bytes32 public constant EMERGENCY_ROLE = keccak256("EMERGENCY_ROLE")
```


### MAX_LOCK_TIME
Maximum lock time for QTI tokens

Prevents extremely long locks that could impact governance


```solidity
uint256 public constant MAX_LOCK_TIME = 365 days
```


### MAX_BATCH_SIZE
Maximum batch size for lock operations to prevent DoS

Prevents out-of-gas attacks through large arrays


```solidity
uint256 public constant MAX_BATCH_SIZE = 100
```


### MAX_UNLOCK_BATCH_SIZE
Maximum batch size for unlock operations to prevent DoS

Prevents out-of-gas attacks through large user arrays


```solidity
uint256 public constant MAX_UNLOCK_BATCH_SIZE = 50
```


### MAX_VOTE_BATCH_SIZE
Maximum batch size for voting operations to prevent DoS

Prevents out-of-gas attacks through large proposal arrays


```solidity
uint256 public constant MAX_VOTE_BATCH_SIZE = 50
```


### MIN_LOCK_TIME
Minimum lock time for vote-escrow (1 week)

Prevents very short locks that could manipulate governance

Value: 7 days


```solidity
uint256 public constant MIN_LOCK_TIME = 7 days
```


### WEEK
Week duration in seconds (7 days)

Used for time calculations and voting periods

Value: 7 days = 604,800 seconds


```solidity
uint256 public constant WEEK = 7 days
```


### MAX_VE_QTI_MULTIPLIER
Maximum voting power multiplier (4x)

Maximum voting power a user can achieve through locking

Value: 4 (400% voting power for maximum lock)


```solidity
uint256 public constant MAX_VE_QTI_MULTIPLIER = 4
```


### MAX_TIME_ELAPSED
Maximum time elapsed for calculations to prevent manipulation

Caps time-based calculations to prevent timestamp manipulation


```solidity
uint256 public constant MAX_TIME_ELAPSED = 10 * 365 days
```


### PROPOSAL_EXECUTION_DELAY
Mandatory delay between a proposal's voting end and its execution

Post-vote governance timelock. A passed proposal cannot execute until this delay has
elapsed after `endTime`, giving the community time to react to a malicious proposal
before it self-executes role-gated changes. Fixed (not a storage variable) to avoid a
storage-layout change on the live proxy; adjustable later via upgrade if needed.


```solidity
uint256 public constant PROPOSAL_EXECUTION_DELAY = 2 days
```


### TOTAL_SUPPLY_CAP
Total supply cap (100 million QTI)

Fixed supply cap for tokenomics

Value: 100,000,000 * 10^18 = 100,000,000 QTI


```solidity
uint256 public constant TOTAL_SUPPLY_CAP = 100_000_000 * 1e18
```


### TIME_PROVIDER
TimeProvider contract for centralized time management

Used to replace direct block.timestamp usage for testability and consistency


```solidity
TimeProvider public immutable TIME_PROVIDER
```


## State Variables
### locks
Vote-escrow locks per user address

Maps user addresses to their lock information

Used to track locked tokens and voting power


```solidity
mapping(address => LockInfo) public locks
```


### totalLocked
Total QTI tokens locked in vote-escrow

Sum of all locked amounts across all users

Used for protocol analytics and governance metrics


```solidity
uint256 public totalLocked
```


### totalVotingPower
Total voting power across all locked tokens

Sum of all voting power across all users

Used for governance quorum calculations


```solidity
uint256 public totalVotingPower
```


### proposals
Governance proposals by proposal ID

Maps proposal IDs to proposal data

Used to store and retrieve proposal information


```solidity
mapping(uint256 => Proposal) public proposals
```


### nextProposalId
Next proposal ID to be assigned

Auto-incremented for each new proposal

Used to generate unique proposal identifiers


```solidity
uint256 public nextProposalId
```


### proposalThreshold
Minimum QTI required to create a governance proposal

Prevents spam proposals and ensures serious governance participation

Can be updated by governance


```solidity
uint256 public proposalThreshold
```


### minVotingPeriod
Minimum voting period duration

Ensures adequate time for community discussion and voting

Can be updated by governance


```solidity
uint256 public minVotingPeriod
```


### maxVotingPeriod
Maximum voting period duration

Prevents excessively long voting periods

Can be updated by governance


```solidity
uint256 public maxVotingPeriod
```


### quorumVotes
Quorum required for proposal to pass

Minimum number of votes needed for a proposal to be considered valid

Can be updated by governance


```solidity
uint256 public quorumVotes
```


### treasury
Treasury address for protocol fees

Address where protocol fees are collected and distributed

Can be updated by governance


```solidity
address public treasury
```


### _flashLoanBalanceBefore
Balance before flash loan check (used by flashLoanProtection modifier)


```solidity
uint256 private _flashLoanBalanceBefore
```


### decentralizationStartTime
Progressive decentralization parameters

Start time for the decentralization process

Duration of the decentralization process

Current level of decentralization (0-10000)


```solidity
uint256 public decentralizationStartTime
```


### decentralizationDuration

```solidity
uint256 public decentralizationDuration
```


### currentDecentralizationLevel

```solidity
uint256 public currentDecentralizationLevel
```


### proposalExecutionTime
Execution time for each proposal (with random delay)


```solidity
mapping(uint256 => uint256) public proposalExecutionTime
```


### proposalExecutionHash
Execution hash for each proposal (for verification)


```solidity
mapping(uint256 => bytes32) public proposalExecutionHash
```


### proposalScheduled
Whether a proposal has been scheduled for execution


```solidity
mapping(uint256 => bool) public proposalScheduled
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

Uses the FlashLoanProtectionLibrary to check QTI balance consistency


```solidity
modifier flashLoanProtection() ;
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

Constructor for QTI token contract

Sets up the time provider and disables initializers for security

**Notes:**
- security: Validates time provider address and disables initializers

- validation: Validates input parameters and business logic constraints

- state-changes: Sets immutable time provider and disables initializers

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

Initializes the QTI token contract

Sets up the governance token with initial configuration and assigns roles to admin

**Notes:**
- security: Validates all input addresses and enforces security checks

- validation: Validates input parameters and business logic constraints

- state-changes: Initializes all contract state variables

- events: Emits relevant events for state changes

- errors: Throws custom errors for invalid conditions

- reentrancy: Not protected by a reentrancy guard

- access: Restricted to initializer modifier

- oracle: No oracle dependencies


```solidity
function initialize(address admin, address _treasury, address _timelock) public initializer;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`admin`|`address`|Address that receives admin and governance roles|
|`_treasury`|`address`|Treasury address for protocol fees|
|`_timelock`|`address`|Timelock contract address for secure upgrades|


### lock

Locks QTI tokens for a specified duration to earn voting power (veQTI)

Longer lock periods generate more voting power via time-weighted calculations

**Notes:**
- security: Validates input parameters and enforces security checks

- validation: Validates input parameters and business logic constraints

- state-changes: Updates contract state variables

- events: Emits relevant events for state changes

- errors: Throws custom errors for invalid conditions

- reentrancy: Protected by flashLoanProtection modifier

- access: Restricted to authorized roles

- oracle: Not applicable - no oracle dependency


```solidity
function lock(uint256 amount, uint256 lockTime) external whenNotPaused flashLoanProtection returns (uint256 veQTI);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`amount`|`uint256`|The amount of QTI tokens to lock|
|`lockTime`|`uint256`|The duration to lock tokens (in seconds)|

**Returns**

|Name|Type|Description|
|----|----|-----------|
|`veQTI`|`uint256`|The amount of voting power (veQTI) earned from this lock|


### unlock

Unlock QTI tokens after lock period expires

Releases locked QTI tokens and removes voting power when lock period has expired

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
function unlock() external whenNotPaused returns (uint256 amount);
```
**Returns**

|Name|Type|Description|
|----|----|-----------|
|`amount`|`uint256`|Amount of QTI unlocked|


### batchLock

Batch lock QTI tokens for voting power for multiple amounts

Efficiently locks multiple amounts with different lock times in a single transaction

**Notes:**
- security: Validates input parameters and enforces security checks

- validation: Validates input parameters and business logic constraints

- state-changes: Updates contract state variables

- events: Emits relevant events for state changes

- errors: Throws custom errors for invalid conditions

- reentrancy: Protected by flashLoanProtection modifier

- access: Restricted to authorized roles

- oracle: Not applicable - no oracle dependency


```solidity
function batchLock(uint256[] calldata amounts, uint256[] calldata lockTimes)
    external
    whenNotPaused
    flashLoanProtection
    returns (uint256[] memory veQTIAmounts);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`amounts`|`uint256[]`|Array of QTI amounts to lock|
|`lockTimes`|`uint256[]`|Array of lock durations (must be >= MIN_LOCK_TIME)|

**Returns**

|Name|Type|Description|
|----|----|-----------|
|`veQTIAmounts`|`uint256[]`|Array of voting power calculated for each locked amount|


### _validateBatchLockInputs

Validates basic batch lock inputs

Ensures array lengths match and batch size is within limits

**Notes:**
- security: Validates input parameters and enforces security checks

- validation: Validates input parameters and business logic constraints

- state-changes: No state changes

- events: No events emitted

- errors: Throws custom errors for invalid conditions

- reentrancy: No reentrancy protection needed

- access: Internal function

- oracle: No oracle dependencies


```solidity
function _validateBatchLockInputs(uint256[] calldata amounts, uint256[] calldata lockTimes) internal pure;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`amounts`|`uint256[]`|Array of QTI amounts to lock|
|`lockTimes`|`uint256[]`|Array of lock durations|


### _validateAndCalculateTotalAmount

Validates all amounts and lock times, returns total amount

Ensures all amounts and lock times are valid and calculates total amount

**Notes:**
- security: Validates input parameters and enforces security checks

- validation: Validates input parameters and business logic constraints

- state-changes: No state changes

- events: No events emitted

- errors: Throws custom errors for invalid conditions

- reentrancy: No reentrancy protection needed

- access: Internal function

- oracle: No oracle dependencies


```solidity
function _validateAndCalculateTotalAmount(uint256[] calldata amounts, uint256[] calldata lockTimes)
    internal
    pure
    returns (uint256 totalAmount);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`amounts`|`uint256[]`|Array of QTI amounts to lock|
|`lockTimes`|`uint256[]`|Array of lock durations|

**Returns**

|Name|Type|Description|
|----|----|-----------|
|`totalAmount`|`uint256`|Total amount of QTI to be locked|


### _processBatchLocks

Processes all locks and calculates totals

Processes batch lock operations and calculates total voting power and amounts

**Notes:**
- security: Validates input parameters and enforces security checks

- validation: Validates input parameters and business logic constraints

- state-changes: Updates contract state variables

- events: Emits relevant events for state changes

- errors: Throws custom errors for invalid conditions

- reentrancy: No reentrancy protection needed

- access: Internal function

- oracle: No oracle dependencies


```solidity
function _processBatchLocks(
    uint256[] calldata amounts,
    uint256[] calldata lockTimes,
    uint256[] memory veQTIAmounts,
    LockInfo storage lockInfo
) internal returns (uint256 totalNewVotingPower, uint256 totalNewAmount);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`amounts`|`uint256[]`|Array of QTI amounts to lock|
|`lockTimes`|`uint256[]`|Array of lock durations|
|`veQTIAmounts`|`uint256[]`|Array to store calculated voting power amounts|
|`lockInfo`|`LockInfo`|Storage reference to user's lock information|

**Returns**

|Name|Type|Description|
|----|----|-----------|
|`totalNewVotingPower`|`uint256`|Total new voting power from all locks|
|`totalNewAmount`|`uint256`|Total new amount locked|


### _calculateUnlockTime

Calculates unlock time with proper validation

Calculates new unlock time based on current timestamp and lock duration

**Notes:**
- security: Validates input parameters and enforces security checks

- validation: Validates input parameters and business logic constraints

- state-changes: No state changes

- events: No events emitted

- errors: Throws custom errors for invalid conditions

- reentrancy: No reentrancy protection needed

- access: Internal function

- oracle: No oracle dependencies


```solidity
function _calculateUnlockTime(uint256 currentTimestamp, uint256 lockTime, uint256 existingUnlockTime)
    internal
    pure
    returns (uint256 newUnlockTime);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`currentTimestamp`|`uint256`|Current timestamp for calculation|
|`lockTime`|`uint256`|Duration to lock tokens|
|`existingUnlockTime`|`uint256`|Existing unlock time if already locked|

**Returns**

|Name|Type|Description|
|----|----|-----------|
|`newUnlockTime`|`uint256`|Calculated unlock time|


### _calculateVotingPower

Calculates voting power with overflow protection

Calculates voting power based on amount and lock time with overflow protection

**Notes:**
- security: Validates input parameters and enforces security checks

- validation: Validates input parameters and business logic constraints

- state-changes: No state changes

- events: No events emitted

- errors: Throws custom errors for invalid conditions

- reentrancy: No reentrancy protection needed

- access: Internal function

- oracle: No oracle dependencies


```solidity
function _calculateVotingPower(uint256 amount, uint256 lockTime) internal pure returns (uint256);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`amount`|`uint256`|Amount of QTI tokens to lock|
|`lockTime`|`uint256`|Duration to lock tokens|

**Returns**

|Name|Type|Description|
|----|----|-----------|
|`<none>`|`uint256`|votingPower Calculated voting power|


### _updateLockInfo

Updates lock info with overflow checks

Updates user's lock information with new amounts and times

**Notes:**
- security: Validates input parameters and enforces security checks

- validation: Validates input parameters and business logic constraints

- state-changes: Updates contract state variables

- events: No events emitted

- errors: Throws custom errors for invalid conditions

- reentrancy: No reentrancy protection needed

- access: Internal function

- oracle: No oracle dependencies


```solidity
function _updateLockInfo(
    LockInfo storage lockInfo,
    uint256 totalNewAmount,
    uint256 newUnlockTime,
    uint256 totalNewVotingPower,
    uint256 lockTime
) internal;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`lockInfo`|`LockInfo`|Storage reference to user's lock information|
|`totalNewAmount`|`uint256`|Total new amount to lock|
|`newUnlockTime`|`uint256`|New unlock time|
|`totalNewVotingPower`|`uint256`|Total new voting power|
|`lockTime`|`uint256`|Lock duration|


### _updateGlobalTotalsAndTransfer

Updates global totals and transfers tokens

Updates global locked amounts and voting power, then transfers tokens

**Notes:**
- security: Validates input parameters and enforces security checks

- validation: Validates input parameters and business logic constraints

- state-changes: Updates contract state variables

- events: Emits relevant events for state changes

- errors: Throws custom errors for invalid conditions

- reentrancy: No reentrancy protection needed

- access: Internal function

- oracle: No oracle dependencies


```solidity
function _updateGlobalTotalsAndTransfer(uint256 totalAmount, uint256 oldVotingPower, uint256 totalNewVotingPower)
    internal;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`totalAmount`|`uint256`|Total amount of tokens to lock|
|`oldVotingPower`|`uint256`|Previous voting power|
|`totalNewVotingPower`|`uint256`|New total voting power|


### batchUnlock

Batch unlock QTI tokens for multiple users (admin function)

Efficiently unlocks tokens for multiple users in a single transaction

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
function batchUnlock(address[] calldata users)
    external
    onlyRole(GOVERNANCE_ROLE)
    whenNotPaused
    returns (uint256[] memory amounts);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`users`|`address[]`|Array of user addresses to unlock for|

**Returns**

|Name|Type|Description|
|----|----|-----------|
|`amounts`|`uint256[]`|Array of QTI amounts unlocked|


### _processOneBatchUnlock

Unlocks one user's lock and transfers tokens (used by batchUnlock to reduce stack depth)

Clears lock state, transfers QTI from contract to user, emits TokensUnlocked and VotingPowerUpdated

**Notes:**
- security: Lock expiry and non-zero amount checked; internal only

- validation: unlockTime <= currentTimestamp, lockInfo.amount > 0

- state-changes: locks[user], _transfer

- events: TokensUnlocked, VotingPowerUpdated

- errors: LockNotExpired, NothingToUnlock

- reentrancy: ERC20 transfer; caller expected under nonReentrant

- access: Internal

- oracle: None; timestamp passed in


```solidity
function _processOneBatchUnlock(address user, uint256 currentTimestamp)
    internal
    returns (uint256 amount, uint256 oldVotingPower);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`user`|`address`|Address to unlock for|
|`currentTimestamp`|`uint256`|Current time from TimeProvider|

**Returns**

|Name|Type|Description|
|----|----|-----------|
|`amount`|`uint256`|Amount unlocked|
|`oldVotingPower`|`uint256`|Voting power removed|


### batchTransfer

Batch transfer QTI tokens to multiple addresses

Efficiently transfers tokens to multiple recipients in a single transaction

**Notes:**
- security: Validates input parameters and enforces security checks

- validation: Validates input parameters and business logic constraints

- state-changes: Updates contract state variables

- events: Emits relevant events for state changes

- errors: Throws custom errors for invalid conditions

- reentrancy: Protected by flashLoanProtection modifier

- access: No access restrictions

- oracle: No oracle dependencies


```solidity
function batchTransfer(address[] calldata recipients, uint256[] calldata amounts)
    external
    whenNotPaused
    flashLoanProtection
    returns (bool);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`recipients`|`address[]`|Array of recipient addresses|
|`amounts`|`uint256[]`|Array of amounts to transfer|

**Returns**

|Name|Type|Description|
|----|----|-----------|
|`<none>`|`bool`|success True if all transfers were successful|


### getVotingPower

Get voting power for an address with linear decay

Calculates current voting power with linear decay over time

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
function getVotingPower(address user) external view returns (uint256 votingPower);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`user`|`address`|Address to get voting power for|

**Returns**

|Name|Type|Description|
|----|----|-----------|
|`votingPower`|`uint256`|Current voting power of the user (decays linearly over time)|


### updateVotingPower

Update voting power for the caller based on current time

Updates voting power based on current time and lock duration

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
function updateVotingPower() external returns (uint256 newVotingPower);
```
**Returns**

|Name|Type|Description|
|----|----|-----------|
|`newVotingPower`|`uint256`|Updated voting power|


### getLockInfo

Get lock info for an address

Returns comprehensive lock information for a user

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
function getLockInfo(address user)
    external
    view
    returns (
        uint256 amount,
        uint256 unlockTime,
        uint256 votingPower,
        uint256 lastClaimTime,
        uint256 initialVotingPower,
        uint256 lockTime
    );
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`user`|`address`|Address to get lock info for|

**Returns**

|Name|Type|Description|
|----|----|-----------|
|`amount`|`uint256`|Locked QTI amount|
|`unlockTime`|`uint256`|Timestamp when lock expires|
|`votingPower`|`uint256`|Current voting power|
|`lastClaimTime`|`uint256`|Last claim time (for future use)|
|`initialVotingPower`|`uint256`|Initial voting power when locked|
|`lockTime`|`uint256`|Original lock duration|


### createProposal

Create a new governance proposal

Creates a new governance proposal with specified parameters and voting period

**Notes:**
- security: Validates input parameters and enforces security checks

- validation: Validates input parameters and business logic constraints

- state-changes: Updates contract state variables

- events: Emits relevant events for state changes

- errors: Throws custom errors for invalid conditions

- reentrancy: Not protected by a reentrancy guard

- access: Restricted to authorized roles

- oracle: No oracle dependencies


```solidity
function createProposal(string calldata description, uint256 votingPeriod, bytes calldata data)
    external
    whenNotPaused
    returns (uint256 proposalId);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`description`|`string`|Proposal description|
|`votingPeriod`|`uint256`|Voting period in seconds|
|`data`|`bytes`|Execution data (function calls)|

**Returns**

|Name|Type|Description|
|----|----|-----------|
|`proposalId`|`uint256`|Unique identifier for the created proposal|


### vote

Vote on a proposal

Allows users to vote on governance proposals with their voting power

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
function vote(uint256 proposalId, bool support) external whenNotPaused;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`proposalId`|`uint256`|Proposal ID|
|`support`|`bool`|True for yes, false for no|


### batchVote

Batch vote on multiple proposals

Efficiently votes on multiple proposals in a single transaction

**Notes:**
- security: Validates input parameters and enforces security checks

- validation: Validates input parameters and business logic constraints

- state-changes: Updates contract state variables

- events: Emits relevant events for state changes

- errors: Throws custom errors for invalid conditions

- reentrancy: Protected by flashLoanProtection modifier

- access: Restricted to authorized roles

- oracle: Not applicable - no oracle dependency


```solidity
function batchVote(uint256[] calldata proposalIds, bool[] calldata supportVotes)
    external
    whenNotPaused
    flashLoanProtection;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`proposalIds`|`uint256[]`|Array of proposal IDs to vote on|
|`supportVotes`|`bool[]`|Array of vote directions (true for yes, false for no)|


### executeProposal

Execute a successful proposal

Executes a proposal that has passed voting and meets quorum requirements

**Notes:**
- security: Validates input parameters and enforces security checks

- validation: Validates input parameters and business logic constraints

- state-changes: Updates contract state variables

- events: Emits relevant events for state changes

- errors: Throws custom errors for invalid conditions

- reentrancy: Protected by reentrancy guard

- access: Restricted to authorized roles

- oracle: Not applicable - no oracle dependency


```solidity
function executeProposal(uint256 proposalId) external nonReentrant;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`proposalId`|`uint256`|Proposal ID|


### getProposalExecutionInfo

Get execution information for a scheduled proposal

Returns execution status and timing information for a proposal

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
function getProposalExecutionInfo(uint256 proposalId)
    external
    view
    returns (bool scheduled, uint256 executionTime, bool canExecute);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`proposalId`|`uint256`|Proposal ID|

**Returns**

|Name|Type|Description|
|----|----|-----------|
|`scheduled`|`bool`|Whether the proposal is scheduled|
|`executionTime`|`uint256`|When the proposal can be executed|
|`canExecute`|`bool`|Whether the proposal can be executed now|


### getProposalExecutionHash

Get the execution hash for a scheduled proposal

Returns the execution hash required to execute a scheduled proposal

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
function getProposalExecutionHash(uint256 proposalId) external view returns (bytes32 executionHash);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`proposalId`|`uint256`|Proposal ID|

**Returns**

|Name|Type|Description|
|----|----|-----------|
|`executionHash`|`bytes32`|Hash required to execute the proposal|


### cancelProposal

Cancel a proposal (only proposer or admin)

Allows proposer or admin to cancel a proposal before execution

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
function cancelProposal(uint256 proposalId) external;
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`proposalId`|`uint256`|Proposal ID|


### getProposal

Get proposal details

Returns comprehensive proposal information including voting results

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
function getProposal(uint256 proposalId)
    external
    view
    returns (
        address proposer,
        uint256 startTime,
        uint256 endTime,
        uint256 forVotes,
        uint256 againstVotes,
        bool executed,
        bool canceled,
        string memory description
    );
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`proposalId`|`uint256`|Proposal ID|

**Returns**

|Name|Type|Description|
|----|----|-----------|
|`proposer`|`address`|Address of the proposer|
|`startTime`|`uint256`|Timestamp when voting starts|
|`endTime`|`uint256`|Timestamp when voting ends|
|`forVotes`|`uint256`|Total votes in favor|
|`againstVotes`|`uint256`|Total votes against|
|`executed`|`bool`|Whether the proposal was executed|
|`canceled`|`bool`|Whether the proposal was canceled|
|`description`|`string`|Proposal description|


### getReceipt

Get voting receipt for a user

Returns voting information for a specific user on a specific proposal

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
function getReceipt(uint256 proposalId, address voter)
    external
    view
    returns (bool hasVoted, bool support, uint256 votes);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`proposalId`|`uint256`|Proposal ID|
|`voter`|`address`|Address of the voter|

**Returns**

|Name|Type|Description|
|----|----|-----------|
|`hasVoted`|`bool`|Whether the user has voted|
|`support`|`bool`|True for yes vote, false for no vote|
|`votes`|`uint256`|Number of votes cast|


### updateGovernanceParameters

Update governance parameters

Updates governance parameters including proposal threshold, voting period, and quorum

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
function updateGovernanceParameters(uint256 _proposalThreshold, uint256 _minVotingPeriod, uint256 _quorumVotes)
    external
    onlyRole(GOVERNANCE_ROLE);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`_proposalThreshold`|`uint256`|New minimum QTI required to propose|
|`_minVotingPeriod`|`uint256`|New minimum voting period|
|`_quorumVotes`|`uint256`|New quorum required for proposals to pass|


### updateTreasury

Update treasury address

Updates the treasury address for protocol fee collection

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
function updateTreasury(address _treasury) external onlyRole(GOVERNANCE_ROLE);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`_treasury`|`address`|New treasury address|


### updateDecentralizationLevel

Update decentralization level

This function is intended to be called periodically by the governance
to update the decentralization level based on the elapsed time.
Includes bounds checking to prevent timestamp manipulation.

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
function updateDecentralizationLevel() external onlyRole(GOVERNANCE_ROLE);
```

### _calculateVotingPowerMultiplier

Calculate voting power multiplier based on lock time

Calculates linear multiplier from 1x to 4x based on lock duration

**Notes:**
- security: Validates input parameters and enforces security checks

- validation: Validates input parameters and business logic constraints

- state-changes: No state changes

- events: No events emitted

- errors: Throws custom errors for invalid conditions

- reentrancy: No reentrancy protection needed

- access: Internal function

- oracle: No oracle dependencies


```solidity
function _calculateVotingPowerMultiplier(uint256 lockTime) internal pure returns (uint256);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`lockTime`|`uint256`|Duration of the lock|

**Returns**

|Name|Type|Description|
|----|----|-----------|
|`<none>`|`uint256`|multiplier Voting power multiplier|


### _effectiveLockDuration

Derives the effective lock duration of a (merged) position from its unlock time

Used by lock()/batchLock() so a top-up recomputes voting power over the FULL merged
position against its remaining lock duration, clamped to [MIN_LOCK_TIME, MAX_LOCK_TIME].
For a fresh lock this returns exactly the supplied lockTime, preserving prior behavior.

**Notes:**
- security: Pure-ish read of TimeProvider; no external state mutation

- validation: Clamps to [MIN_LOCK_TIME, MAX_LOCK_TIME] so the multiplier stays in range

- state-changes: No state changes

- events: No events emitted

- errors: No errors thrown

- reentrancy: No reentrancy protection needed

- access: Internal function

- oracle: No oracle dependencies


```solidity
function _effectiveLockDuration(uint256 unlockTime) internal view returns (uint256 duration);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`unlockTime`|`uint256`|Absolute unlock timestamp of the merged position|

**Returns**

|Name|Type|Description|
|----|----|-----------|
|`duration`|`uint256`|Effective remaining lock duration in seconds, clamped to valid bounds|


### _updateVotingPower

Update voting power for a user based on current time

Updates voting power based on current time and lock duration with linear decay

**Notes:**
- security: Validates input parameters and enforces security checks

- validation: Validates input parameters and business logic constraints

- state-changes: Updates contract state variables

- events: Emits relevant events for state changes

- errors: Throws custom errors for invalid conditions

- reentrancy: No reentrancy protection needed

- access: Internal function

- oracle: No oracle dependencies


```solidity
function _updateVotingPower(address user) internal returns (uint256 newVotingPower);
```
**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`user`|`address`|Address of the user to update|

**Returns**

|Name|Type|Description|
|----|----|-----------|
|`newVotingPower`|`uint256`|Updated voting power|


### decimals

Returns the number of decimals for the QTI token

Always returns 18 for standard ERC20 compatibility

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
function decimals() public pure override returns (uint8);
```
**Returns**

|Name|Type|Description|
|----|----|-----------|
|`<none>`|`uint8`|The number of decimals (18)|


### pause

Pauses all token operations including transfers and governance

Emergency function to halt all contract operations when needed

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

Unpauses all token operations

Resumes normal contract operations after emergency is resolved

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

Recover accidentally sent tokens to treasury only

Recovers accidentally sent tokens to the treasury address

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

Recover accidentally sent ETH to treasury address only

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

### getGovernanceInfo

Get current governance information

Returns comprehensive governance information including totals and parameters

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
function getGovernanceInfo()
    external
    view
    returns (
        uint256 totalLocked_,
        uint256 totalVotingPower_,
        uint256 proposalThreshold_,
        uint256 quorumVotes_,
        uint256 currentDecentralizationLevel_
    );
```
**Returns**

|Name|Type|Description|
|----|----|-----------|
|`totalLocked_`|`uint256`|Total QTI tokens locked in vote-escrow|
|`totalVotingPower_`|`uint256`|Total voting power across all locked tokens|
|`proposalThreshold_`|`uint256`|Minimum QTI required to propose|
|`quorumVotes_`|`uint256`|Quorum required for proposals to pass|
|`currentDecentralizationLevel_`|`uint256`|Current decentralization level (0-10000)|


## Events
### TokensLocked
Emitted when tokens are locked for voting power

OPTIMIZED: Indexed amount and unlockTime for efficient filtering


```solidity
event TokensLocked(address indexed user, uint256 indexed amount, uint256 indexed unlockTime, uint256 votingPower);
```

**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`user`|`address`|Address of the user who locked tokens|
|`amount`|`uint256`|Amount of QTI locked|
|`unlockTime`|`uint256`|Timestamp when the lock expires|
|`votingPower`|`uint256`|Voting power calculated for the locked amount|

### TokensUnlocked
Emitted when tokens are unlocked after lock period expires

OPTIMIZED: Indexed amount for efficient filtering by unlock size


```solidity
event TokensUnlocked(address indexed user, uint256 indexed amount, uint256 votingPower);
```

**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`user`|`address`|Address of the user who unlocked tokens|
|`amount`|`uint256`|Amount of QTI unlocked|
|`votingPower`|`uint256`|Voting power before unlocking|

### VotingPowerUpdated
Emitted when voting power for an address is updated


```solidity
event VotingPowerUpdated(address indexed user, uint256 oldPower, uint256 newPower);
```

**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`user`|`address`|Address of the user whose voting power changed|
|`oldPower`|`uint256`|Previous voting power|
|`newPower`|`uint256`|New voting power|

### ProposalCreated
Emitted when a new governance proposal is created


```solidity
event ProposalCreated(uint256 indexed proposalId, address indexed proposer, string description);
```

**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`proposalId`|`uint256`|Unique identifier for the proposal|
|`proposer`|`address`|Address of the proposer|
|`description`|`string`|Description of the proposal|

### Voted
Emitted when a user votes on a proposal

OPTIMIZED: Indexed support for efficient filtering by vote direction


```solidity
event Voted(uint256 indexed proposalId, address indexed voter, bool indexed support, uint256 votes);
```

**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`proposalId`|`uint256`|Unique identifier for the proposal|
|`voter`|`address`|Address of the voter|
|`support`|`bool`|True for yes vote, false for no vote|
|`votes`|`uint256`|Number of votes cast|

### ProposalExecuted
Emitted when a proposal is successfully executed


```solidity
event ProposalExecuted(uint256 indexed proposalId);
```

**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`proposalId`|`uint256`|Unique identifier for the executed proposal|

### ProposalCanceled
Emitted when a proposal is canceled


```solidity
event ProposalCanceled(uint256 indexed proposalId);
```

**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`proposalId`|`uint256`|Unique identifier for the canceled proposal|

### GovernanceParametersUpdated
Emitted when governance parameters are updated

OPTIMIZED: Indexed parameter type for efficient filtering


```solidity
event GovernanceParametersUpdated(
    string indexed parameterType, uint256 proposalThreshold, uint256 minVotingPeriod, uint256 quorumVotes
);
```

**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`parameterType`|`string`||
|`proposalThreshold`|`uint256`|New minimum QTI required to propose|
|`minVotingPeriod`|`uint256`|New minimum voting period|
|`quorumVotes`|`uint256`|New quorum required for proposals to pass|

### DecentralizationLevelUpdated
Emitted when the decentralization level is updated

OPTIMIZED: Indexed level for efficient filtering by decentralization stage


```solidity
event DecentralizationLevelUpdated(uint256 indexed newLevel);
```

**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`newLevel`|`uint256`|New decentralization level (0-10000)|

### ETHRecovered
Emitted when ETH is recovered from the contract


```solidity
event ETHRecovered(address indexed to, uint256 indexed amount);
```

**Parameters**

|Name|Type|Description|
|----|----|-----------|
|`to`|`address`|Recipient address|
|`amount`|`uint256`|Amount of ETH recovered|

## Structs
### BatchLockState
Vote-escrow lock information for each user

Stores locked amount, unlock time, voting power, and claim time

Used to calculate governance power and manage locks

OPTIMIZED: Fields ordered for optimal storage packing


```solidity
struct BatchLockState {
    uint256 currentTimestamp;
    uint256 existingUnlockTime;
    uint256 finalUnlockTime;
    uint256 finalLockTime;
    uint256 newUnlockTime;
    uint256 newVotingPower;
}
```

### LockInfo

```solidity
struct LockInfo {
    uint96 amount; // Locked QTI amount in wei (18 decimals) - 12 bytes
    uint96 votingPower; // Current voting power (calculated) - 12 bytes
    uint96 initialVotingPower; // Initial voting power when locked - 12 bytes
    uint32 unlockTime; // Timestamp when lock expires - 4 bytes
    uint32 lastClaimTime; // Last claim time (for future use) - 4 bytes
    uint32 lockTime; // Original lock duration - 4 bytes
}
```

### Proposal
Governance proposal structure

Stores all proposal data including voting results and execution info

Used for governance decision making


```solidity
struct Proposal {
    address proposer; // Address that created the proposal
    uint256 startTime; // Timestamp when voting starts
    uint256 endTime; // Timestamp when voting ends
    uint256 forVotes; // Total votes in favor
    uint256 againstVotes; // Total votes against
    bool executed; // Whether proposal was executed
    bool canceled; // Whether proposal was canceled
    string description; // Human-readable proposal description
    bytes data; // Execution data (function calls)
    mapping(address => Receipt) receipts; // Individual voting receipts
}
```

### Receipt
Voting receipt for each voter in a proposal

Stores individual voting information for each user

Used to prevent double voting and track individual votes


```solidity
struct Receipt {
    bool hasVoted; // Whether user has voted on this proposal
    bool support; // True for yes vote, false for no vote
    uint256 votes; // Number of votes cast (voting power used)
}
```
