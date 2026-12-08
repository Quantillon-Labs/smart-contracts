// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {ITimelockUpgradeable} from "./ITimelockUpgradeable.sol";

/**
 * @title ISecureUpgradeable
 * @notice Interface for the SecureUpgradeable base contract
 * @author Quantillon Protocol - Nicolas Bellengé - @chewbaccoin
 * @custom:security-contact team@quantillon.money
 */
interface ISecureUpgradeable {
    /**
     * @notice Initializes the secure upgradeable contract
     * @dev Sets up the secure upgradeable with initial configuration and assigns roles to admin
     * @param admin Address that receives admin roles
     * @custom:security Validates input parameters and enforces security checks
     * @custom:validation Validates input parameters and business logic constraints
     * @custom:state-changes Updates contract state variables
     * @custom:events Emits relevant events for state changes
     * @custom:errors Throws custom errors for invalid conditions
     * @custom:reentrancy Not protected by a reentrancy guard
     * @custom:access Restricted to initializer modifier
     * @custom:oracle No oracle dependencies
     */
    function initialize(address admin) external;
    
    /**
     * @notice Set the timelock contract
     * @dev Configures the timelock contract for secure upgrade management
     * @param _timelock Address of the timelock contract
      * @custom:security Validates input parameters and enforces security checks
      * @custom:validation Validates input parameters and business logic constraints
      * @custom:state-changes Updates contract state variables
      * @custom:events Emits relevant events for state changes
      * @custom:errors Throws custom errors for invalid conditions
      * @custom:reentrancy Not protected by a reentrancy guard
      * @custom:access Restricted to authorized roles
      * @custom:oracle Not applicable - no oracle dependency
     */
    function setTimelock(address _timelock) external;

    /**
     * @notice Toggle secure upgrades
     * @dev Enables or disables the secure upgrade mechanism
     * @param enabled Whether to enable secure upgrades
      * @custom:security Validates input parameters and enforces security checks
      * @custom:validation Validates input parameters and business logic constraints
      * @custom:state-changes Updates contract state variables
      * @custom:events Emits relevant events for state changes
      * @custom:errors Throws custom errors for invalid conditions
      * @custom:reentrancy Not protected by a reentrancy guard
      * @custom:access Restricted to authorized roles
      * @custom:oracle Not applicable - no oracle dependency
     */
    function toggleSecureUpgrades(bool enabled) external;

    /**
     * @notice Propose an upgrade through the timelock
     * @dev Initiates a secure upgrade proposal with timelock delay
     * @param newImplementation Address of the new implementation
     * @param description Description of the upgrade
     * @param customDelay Optional custom delay
     * @custom:security Validates input parameters and enforces security checks
     * @custom:validation Validates input parameters and business logic constraints
     * @custom:state-changes Updates contract state variables
     * @custom:events Emits relevant events for state changes
     * @custom:errors Throws custom errors for invalid conditions
     * @custom:reentrancy Not protected by a reentrancy guard
     * @custom:access Restricted to authorized roles
     * @custom:oracle Not applicable - no oracle dependency
     */
    function proposeUpgrade(
        address newImplementation,
        string calldata description,
        uint256 customDelay
    ) external;

    /**
     * @notice Execute an upgrade through the timelock
     * @dev Executes a previously proposed upgrade after timelock delay
     * @param newImplementation Address of the new implementation
      * @custom:security Validates input parameters and enforces security checks
      * @custom:validation Validates input parameters and business logic constraints
      * @custom:state-changes Updates contract state variables
      * @custom:events Emits relevant events for state changes
      * @custom:errors Throws custom errors for invalid conditions
      * @custom:reentrancy Not protected by a reentrancy guard
      * @custom:access Restricted to authorized roles
      * @custom:oracle Not applicable - no oracle dependency
     */
    function executeUpgrade(address newImplementation) external;

    /**
     * @notice Emergency upgrade (bypasses timelock, requires emergency mode)
     * @dev Performs immediate upgrade in emergency situations
     * @param newImplementation Address of the new implementation
     * @param description Description of the emergency upgrade
     * @custom:security Validates input parameters and enforces security checks
     * @custom:validation Validates input parameters and business logic constraints
     * @custom:state-changes Updates contract state variables
     * @custom:events Emits relevant events for state changes
     * @custom:errors Throws custom errors for invalid conditions
     * @custom:reentrancy Not protected by a reentrancy guard
     * @custom:access Restricted to authorized roles
     * @custom:oracle Not applicable - no oracle dependency
     */
    function emergencyUpgrade(
        address newImplementation,
        string calldata description
    ) external;

    /**
     * @notice Check if an upgrade is pending
     * @dev Checks if there's a pending upgrade for the given implementation
     * @param implementation Address of the implementation
     * @return isPending Whether the upgrade is pending
      * @custom:security Validates input parameters and enforces security checks
      * @custom:validation Validates input parameters and business logic constraints
      * @custom:state-changes Updates contract state variables
      * @custom:events Emits relevant events for state changes
      * @custom:errors Throws custom errors for invalid conditions
      * @custom:reentrancy Not protected by a reentrancy guard
      * @custom:access Restricted to authorized roles
      * @custom:oracle Not applicable - no oracle dependency
     */
    function isUpgradePending(address implementation) external view returns (bool isPending);

    /**
     * @notice Get pending upgrade details
     * @dev Returns detailed information about a pending upgrade
     * @param implementation Address of the implementation
     * @return upgrade Pending upgrade details
      * @custom:security Validates input parameters and enforces security checks
      * @custom:validation Validates input parameters and business logic constraints
      * @custom:state-changes Updates contract state variables
      * @custom:events Emits relevant events for state changes
      * @custom:errors Throws custom errors for invalid conditions
      * @custom:reentrancy Not protected by a reentrancy guard
      * @custom:access Restricted to authorized roles
      * @custom:oracle Not applicable - no oracle dependency
     */
    function getPendingUpgrade(address implementation) external view returns (ITimelockUpgradeable.PendingUpgrade memory upgrade);

    /**
     * @notice Check if an upgrade can be executed
     * @dev Checks if the timelock delay has passed and upgrade can be executed
     * @param implementation Address of the implementation
     * @return canExecute Whether the upgrade can be executed
      * @custom:security Validates input parameters and enforces security checks
      * @custom:validation Validates input parameters and business logic constraints
      * @custom:state-changes Updates contract state variables
      * @custom:events Emits relevant events for state changes
      * @custom:errors Throws custom errors for invalid conditions
      * @custom:reentrancy Not protected by a reentrancy guard
      * @custom:access Restricted to authorized roles
      * @custom:oracle Not applicable - no oracle dependency
     */
    function canExecuteUpgrade(address implementation) external view returns (bool canExecute);

    /**
     * @notice Get upgrade security status
     * @dev Returns current security configuration for upgrades
     * @return timelockAddress Address of the timelock contract
     * @return secureUpgradesEnabled_ Whether secure upgrades are enabled
     * @return hasTimelock Whether timelock is set
      * @custom:security Validates input parameters and enforces security checks
      * @custom:validation Validates input parameters and business logic constraints
      * @custom:state-changes Updates contract state variables
      * @custom:events Emits relevant events for state changes
      * @custom:errors Throws custom errors for invalid conditions
      * @custom:reentrancy Not protected by a reentrancy guard
      * @custom:access Restricted to authorized roles
      * @custom:oracle Not applicable - no oracle dependency
     */
    function getUpgradeSecurityStatus() external view returns (
        address timelockAddress,
        bool secureUpgradesEnabled_,
        bool hasTimelock
    );

    /**
     * @notice Propose emergency disable of secure upgrades (starts 24‑hour delay window).
     * @dev Increments the emergency‑disable proposal id, resets approvals and sets
     *      a future timestamp after which the proposal can be applied.
     * @custom:security Only callable by an authorized admin role in implementations.
     * @custom:validation Reverts if secure upgrades are already disabled.
     * @custom:state-changes Bumps proposal id, clears approval count and sets `emergencyDisablePendingAt`.
     * @custom:events Emits an event describing the newly created proposal and activation time.
     * @custom:errors Reverts with a protocol‑specific error if secure upgrades are not active.
     * @custom:reentrancy Not applicable – implementations should avoid external calls.
     * @custom:access Restricted to governance/admin roles.
     * @custom:oracle No oracle dependencies.
     */
    function proposeEmergencyDisableSecureUpgrades() external;

    /**
     * @notice Register an admin approval for the currently pending emergency‑disable proposal.
     * @dev Records that the caller has approved the latest proposal and increases
     *      the approval count, enforcing one‑approval‑per‑admin semantics.
     * @custom:security Only callable by an authorized admin role in implementations.
     * @custom:validation Reverts if there is no active proposal or caller already approved.
     * @custom:state-changes Marks the caller as having approved and increments approval count.
     * @custom:events Emits an event with updated approval count.
     * @custom:errors Reverts with protocol‑specific errors on missing proposal or duplicate approval.
     * @custom:reentrancy Not applicable – implementations should avoid external calls.
     * @custom:access Restricted to governance/admin roles.
     * @custom:oracle No oracle dependencies.
     */
    function approveEmergencyDisableSecureUpgrades() external;

    /**
     * @notice Apply pending emergency‑disable once quorum and delay are satisfied.
     * @dev Disables secure upgrades permanently for the implementation once:
     *        - the activation timestamp is reached, and
     *        - the approval count is at least the quorum.
     * @param expectedProposalId Proposal id expected by caller (replay/mismatch protection).
     * @custom:security Only callable by an authorized admin role; enforces timelock and quorum.
     * @custom:validation Reverts on mismatched `expectedProposalId`, missing quorum or no pending proposal.
     * @custom:state-changes Clears pending state and sets `secureUpgradesEnabled` to false.
     * @custom:events Emits an event indicating secure upgrades have been disabled.
     * @custom:errors Reverts with protocol‑specific errors on invalid state or insufficient approvals.
     * @custom:reentrancy Not applicable – implementations should avoid external calls after state changes.
     * @custom:access Restricted to governance/admin roles.
     * @custom:oracle No oracle dependencies.
     */
    function applyEmergencyDisableSecureUpgrades(uint256 expectedProposalId) external;

    /**
     * @notice Enable secure upgrades after emergency
     * @dev Re-enables secure upgrade mechanism after emergency
      * @custom:security Validates input parameters and enforces security checks
      * @custom:validation Validates input parameters and business logic constraints
      * @custom:state-changes Updates contract state variables
      * @custom:events Emits relevant events for state changes
      * @custom:errors Throws custom errors for invalid conditions
      * @custom:reentrancy Not protected by a reentrancy guard
      * @custom:access Restricted to authorized roles
      * @custom:oracle Not applicable - no oracle dependency
     */
    function enableSecureUpgrades() external;

    /**
     * @notice Timestamp when emergency disable can be applied for the current proposal.
     * @dev Returns 0 when there is no active proposal.
     * @return pendingAt Unix timestamp after which `applyEmergencyDisableSecureUpgrades` is allowed.
     * @custom:security View helper; no access restriction.
     * @custom:validation None.
     * @custom:state-changes None – view function only.
     * @custom:events None.
     * @custom:errors None.
     * @custom:reentrancy Not applicable – view function.
     * @custom:access Public.
     * @custom:oracle No oracle dependencies.
     */
    function emergencyDisablePendingAt() external view returns (uint256);

    /**
     * @notice Returns the current emergency‑disable proposal id.
     * @dev Value is 0 when no proposal has ever been created.
     * @return proposalId Identifier of the latest emergency‑disable proposal.
     * @custom:security View helper; no access restriction.
     * @custom:validation None.
     * @custom:state-changes None – view function only.
     * @custom:events None.
     * @custom:errors None.
     * @custom:reentrancy Not applicable – view function.
     * @custom:access Public.
     * @custom:oracle No oracle dependencies.
     */
    function emergencyDisableProposalId() external view returns (uint256);

    /**
     * @notice Returns the current number of admin approvals for the active proposal.
     * @dev Counts how many distinct admin addresses have approved the latest proposal id.
     * @return approvalCount Number of recorded approvals.
     * @custom:security View helper; no access restriction.
     * @custom:validation None.
     * @custom:state-changes None – view function only.
     * @custom:events None.
     * @custom:errors None.
     * @custom:reentrancy Not applicable – view function.
     * @custom:access Public.
     * @custom:oracle No oracle dependencies.
     */
    function emergencyDisableApprovalCount() external view returns (uint256);

    /**
     * @notice Returns the number of approvals required to apply emergency disable.
     * @dev Exposes the implementation’s quorum constant for off‑chain monitoring.
     * @return quorum Number of admin approvals required to execute emergency disable.
     * @custom:security View helper; no access restriction.
     * @custom:validation None.
     * @custom:state-changes None – view function only.
     * @custom:events None.
     * @custom:errors None.
     * @custom:reentrancy Not applicable – view function.
     * @custom:access Public.
     * @custom:oracle No oracle dependencies.
     */
    function emergencyDisableQuorum() external view returns (uint256);

    /**
     * @notice Returns whether a given approver address approved a specific proposal id.
     * @dev MUST return false when `approver` is the zero address or `proposalId` is zero.
     * @param proposalId Proposal identifier to check.
     * @param approver Address of the admin whose approval status is queried.
     * @return hasApproved True if `approver` has approved `proposalId`.
     * @custom:security View helper; no access restriction.
     * @custom:validation Treats invalid inputs as “not approved”.
     * @custom:state-changes None – view function only.
     * @custom:events None.
     * @custom:errors None.
     * @custom:reentrancy Not applicable – view function.
     * @custom:access Public.
     * @custom:oracle No oracle dependencies.
     */
    function hasEmergencyDisableApproval(uint256 proposalId, address approver) external view returns (bool);

    // View functions
    /**
     * @notice Returns the timelock contract address
     * @dev Returns the ITimelockUpgradeable contract instance
     * @return The timelock contract
     * @custom:security Validates input parameters and enforces security checks
     * @custom:validation Validates input parameters and business logic constraints
     * @custom:state-changes Updates contract state variables
     * @custom:events Emits relevant events for state changes
     * @custom:errors Throws custom errors for invalid conditions
     * @custom:reentrancy Not protected by a reentrancy guard
     * @custom:access Restricted to authorized roles
     * @custom:oracle Not applicable - no oracle dependency
     */
    function timelock() external view returns (ITimelockUpgradeable);
    
    /**
     * @notice Returns whether secure upgrades are enabled
     * @dev Indicates if the secure upgrade mechanism is active
     * @return True if secure upgrades are enabled
     * @custom:security Validates input parameters and enforces security checks
     * @custom:validation Validates input parameters and business logic constraints
     * @custom:state-changes Updates contract state variables
     * @custom:events Emits relevant events for state changes
     * @custom:errors Throws custom errors for invalid conditions
     * @custom:reentrancy Not protected by a reentrancy guard
     * @custom:access Restricted to authorized roles
     * @custom:oracle Not applicable - no oracle dependency
     */
    function secureUpgradesEnabled() external view returns (bool);
    
    /**
     * @notice Returns the upgrader role identifier
     * @dev Role that can perform upgrades
     * @return The upgrader role bytes32 identifier
     * @custom:security Validates input parameters and enforces security checks
     * @custom:validation Validates input parameters and business logic constraints
     * @custom:state-changes Updates contract state variables
     * @custom:events Emits relevant events for state changes
     * @custom:errors Throws custom errors for invalid conditions
     * @custom:reentrancy Not protected by a reentrancy guard
     * @custom:access Restricted to authorized roles
     * @custom:oracle Not applicable - no oracle dependency
     */
    function UPGRADER_ROLE() external view returns (bytes32);

    // AccessControl functions
    /**
     * @notice Checks if an account has a specific role
     * @dev Returns true if the account has been granted the role
     * @param role The role to check
     * @param account The account to check
     * @return True if the account has the role
     * @custom:security Validates input parameters and enforces security checks
     * @custom:validation Validates input parameters and business logic constraints
     * @custom:state-changes Updates contract state variables
     * @custom:events Emits relevant events for state changes
     * @custom:errors Throws custom errors for invalid conditions
     * @custom:reentrancy Not protected by a reentrancy guard
     * @custom:access Restricted to authorized roles
     * @custom:oracle Not applicable - no oracle dependency
     */
    function hasRole(bytes32 role, address account) external view returns (bool);
    
    /**
     * @notice Gets the admin role for a given role
     * @dev Returns the role that is the admin of the given role
     * @param role The role to get admin for
     * @return The admin role
     * @custom:security Validates input parameters and enforces security checks
     * @custom:validation Validates input parameters and business logic constraints
     * @custom:state-changes Updates contract state variables
     * @custom:events Emits relevant events for state changes
     * @custom:errors Throws custom errors for invalid conditions
     * @custom:reentrancy Not protected by a reentrancy guard
     * @custom:access Restricted to authorized roles
     * @custom:oracle Not applicable - no oracle dependency
     */
    function getRoleAdmin(bytes32 role) external view returns (bytes32);
    
    /**
     * @notice Grants a role to an account
     * @dev Can only be called by an account with the admin role
     * @param role The role to grant
     * @param account The account to grant the role to
     * @custom:security Validates input parameters and enforces security checks
     * @custom:validation Validates input parameters and business logic constraints
     * @custom:state-changes Updates contract state variables
     * @custom:events Emits relevant events for state changes
     * @custom:errors Throws custom errors for invalid conditions
     * @custom:reentrancy Not protected by a reentrancy guard
     * @custom:access Restricted to authorized roles
     * @custom:oracle Not applicable - no oracle dependency
     */
    function grantRole(bytes32 role, address account) external;
    
    /**
     * @notice Revokes a role from an account
     * @dev Can only be called by an account with the admin role
     * @param role The role to revoke
     * @param account The account to revoke the role from
     * @custom:security Validates input parameters and enforces security checks
     * @custom:validation Validates input parameters and business logic constraints
     * @custom:state-changes Updates contract state variables
     * @custom:events Emits relevant events for state changes
     * @custom:errors Throws custom errors for invalid conditions
     * @custom:reentrancy Not protected by a reentrancy guard
     * @custom:access Restricted to authorized roles
     * @custom:oracle Not applicable - no oracle dependency
     */
    function revokeRole(bytes32 role, address account) external;
    
    /**
     * @notice Renounces a role from the caller
     * @dev The caller gives up their own role
     * @param role The role to renounce
     * @param callerConfirmation Confirmation that the caller is renouncing their own role
     * @custom:security Validates input parameters and enforces security checks
     * @custom:validation Validates input parameters and business logic constraints
     * @custom:state-changes Updates contract state variables
     * @custom:events Emits relevant events for state changes
     * @custom:errors Throws custom errors for invalid conditions
     * @custom:reentrancy Not protected by a reentrancy guard
     * @custom:access Restricted to authorized roles
     * @custom:oracle Not applicable - no oracle dependency
     */
    function renounceRole(bytes32 role, address callerConfirmation) external;

    // UUPS functions
    /**
     * @notice Upgrades the contract to a new implementation
     * @dev Can only be called by accounts with UPGRADER_ROLE
     * @param newImplementation Address of the new implementation contract
     * @custom:security Validates input parameters and enforces security checks
     * @custom:validation Validates input parameters and business logic constraints
     * @custom:state-changes Updates contract state variables
     * @custom:events Emits relevant events for state changes
     * @custom:errors Throws custom errors for invalid conditions
     * @custom:reentrancy Not protected by a reentrancy guard
     * @custom:access Restricted to authorized roles
     * @custom:oracle Not applicable - no oracle dependency
     */
    function upgradeTo(address newImplementation) external;
    
    /**
     * @notice Upgrades the contract to a new implementation and calls a function
     * @dev Can only be called by accounts with UPGRADER_ROLE
     * @param newImplementation Address of the new implementation contract
     * @param data Encoded function call data
     * @custom:security Validates input parameters and enforces security checks
     * @custom:validation Validates input parameters and business logic constraints
     * @custom:state-changes Updates contract state variables
     * @custom:events Emits relevant events for state changes
     * @custom:errors Throws custom errors for invalid conditions
     * @custom:reentrancy Not protected by a reentrancy guard
     * @custom:access Restricted to authorized roles
     * @custom:oracle Not applicable - no oracle dependency
     */
    function upgradeToAndCall(address newImplementation, bytes memory data) external payable;
}
