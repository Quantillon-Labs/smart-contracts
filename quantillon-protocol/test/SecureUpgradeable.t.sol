// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {Test} from "forge-std/Test.sol";
import {VmSafe} from "forge-std/Vm.sol";
import {SecureUpgradeable} from "../src/core/SecureUpgradeable.sol";
import {TimelockUpgradeable} from "../src/core/TimelockUpgradeable.sol";
import {TimeProvider} from "../src/libraries/TimeProviderLibrary.sol";
import {ITimelockUpgradeable} from "../src/interfaces/ITimelockUpgradeable.sol";
import {CommonErrorLibrary} from "../src/libraries/CommonErrorLibrary.sol";
import {ERC1967Proxy} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";

/**
 * @title MockSecureUpgradeable
 * @notice Concrete implementation of SecureUpgradeable for testing
 * @dev Since SecureUpgradeable is abstract, we need a concrete implementation
 */
contract MockSecureUpgradeable is SecureUpgradeable {
    uint256 public version;

    /// @custom:oz-upgrades-unsafe-allow constructor
    constructor() {
        _disableInitializers();
    }

    function initialize(address admin, address _timelock) external initializer {
        __SecureUpgradeable_init(_timelock);
        _grantRole(DEFAULT_ADMIN_ROLE, admin);
        _grantRole(UPGRADER_ROLE, admin);
        version = 1;
    }

    function getVersion() external view returns (uint256) {
        return version;
    }
}

/**
 * @title MockSecureUpgradeableV2
 * @notice Version 2 of the mock contract for upgrade testing
 */
contract MockSecureUpgradeableV2 is SecureUpgradeable {
    uint256 public version;
    uint256 public newFeature;

    /// @custom:oz-upgrades-unsafe-allow constructor
    constructor() {
        _disableInitializers();
    }

    function initialize(address admin, address _timelock) external initializer {
        __SecureUpgradeable_init(_timelock);
        _grantRole(DEFAULT_ADMIN_ROLE, admin);
        _grantRole(UPGRADER_ROLE, admin);
        version = 2;
    }

    function reinitialize() external reinitializer(2) {
        version = 2;
        newFeature = 100;
    }

    function getVersion() external view returns (uint256) {
        return version;
    }
}

/**
 * @title SecureUpgradeableTest
 * @notice Comprehensive test suite for the SecureUpgradeable contract
 *
 * @dev This test suite covers:
 *      - Initialization and setup
 *      - Timelock configuration
 *      - Secure upgrade toggle functionality
 *      - Upgrade proposal flow
 *      - Upgrade execution through timelock
 *      - Emergency upgrade scenarios
 *      - Access control validations
 *      - Edge cases and security scenarios
 *
 * @author Quantillon Protocol
 * @custom:security-contact team@quantillon.money
 */
contract SecureUpgradeableTest is Test {
    // =============================================================================
    // TEST CONTRACTS AND ADDRESSES
    // =============================================================================

    MockSecureUpgradeable public implementation;
    MockSecureUpgradeable public secureContract;
    MockSecureUpgradeableV2 public implementationV2;

    TimelockUpgradeable public timelockImpl;
    TimelockUpgradeable public timelock;

    TimeProvider public timeProviderImpl;
    TimeProvider public timeProvider;

    // Test addresses
    address public admin = address(0x1);
    address public upgrader = address(0x2);
    address public attacker = address(0x3);
    address public signer1 = address(0x4);
    address public signer2 = address(0x5);
    address public signer3 = address(0x6);

    // =============================================================================
    // EVENTS FOR TESTING
    // =============================================================================

    event TimelockSet(address indexed timelock);
    event SecureUpgradesToggled(bool enabled);
    event SecureUpgradeAuthorized(address indexed newImplementation, address indexed authorizedBy, string description);

    // =============================================================================
    // SETUP
    // =============================================================================

    function setUp() public {
        // Deploy TimeProvider
        timeProviderImpl = new TimeProvider();
        bytes memory timeProviderInitData = abi.encodeWithSelector(
            TimeProvider.initialize.selector,
            admin,
            admin,
            admin
        );
        ERC1967Proxy timeProviderProxy = new ERC1967Proxy(address(timeProviderImpl), timeProviderInitData);
        timeProvider = TimeProvider(address(timeProviderProxy));

        // Deploy TimelockUpgradeable
        timelockImpl = new TimelockUpgradeable(timeProvider);
        bytes memory timelockInitData = abi.encodeWithSelector(
            TimelockUpgradeable.initialize.selector,
            admin
        );
        ERC1967Proxy timelockProxy = new ERC1967Proxy(address(timelockImpl), timelockInitData);
        timelock = TimelockUpgradeable(address(timelockProxy));

        // Deploy MockSecureUpgradeable
        implementation = new MockSecureUpgradeable();
        bytes memory initData = abi.encodeWithSelector(
            MockSecureUpgradeable.initialize.selector,
            admin,
            address(timelock)
        );
        ERC1967Proxy proxy = new ERC1967Proxy(address(implementation), initData);
        secureContract = MockSecureUpgradeable(address(proxy));

        // Deploy V2 implementation for upgrade tests
        implementationV2 = new MockSecureUpgradeableV2();

        // Setup roles
        vm.startPrank(admin);
        secureContract.grantRole(secureContract.UPGRADER_ROLE(), upgrader);
        secureContract.grantRole(secureContract.DEFAULT_ADMIN_ROLE(), signer1);

        // Add multi-sig signers to timelock
        timelock.addMultisigSigner(signer1);
        timelock.addMultisigSigner(signer2);

        // Grant timelock roles
        timelock.grantRole(timelock.UPGRADE_PROPOSER_ROLE(), address(secureContract));
        timelock.grantRole(timelock.UPGRADE_EXECUTOR_ROLE(), admin);
        vm.stopPrank();
    }

    function _disableSecureUpgradesWithQuorum() internal returns (uint256 proposalId) {
        vm.prank(admin);
        secureContract.proposeEmergencyDisableSecureUpgrades();
        proposalId = secureContract.emergencyDisableProposalId();
        vm.prank(signer1);
        secureContract.approveEmergencyDisableSecureUpgrades();
        vm.warp(block.timestamp + 24 hours + 1);
        vm.roll(block.number + 7_201);
        vm.prank(admin);
        secureContract.applyEmergencyDisableSecureUpgrades(proposalId);
    }

    // =============================================================================
    // INITIALIZATION TESTS
    // =============================================================================

    function test_Initialization_Success() public view {
        assertEq(secureContract.getVersion(), 1, "Version should be 1");
        assertTrue(secureContract.secureUpgradesEnabled(), "Secure upgrades should be enabled");
        assertEq(address(secureContract.timelock()), address(timelock), "Timelock should be set");
        assertTrue(secureContract.hasRole(secureContract.DEFAULT_ADMIN_ROLE(), admin), "Admin should have admin role");
        assertTrue(secureContract.hasRole(secureContract.UPGRADER_ROLE(), admin), "Admin should have upgrader role");
        assertTrue(secureContract.hasRole(secureContract.UPGRADER_ROLE(), upgrader), "Upgrader should have upgrader role");
    }

    function test_Initialization_EmitsEvents() public {
        MockSecureUpgradeable newImpl = new MockSecureUpgradeable();

        vm.expectEmit(true, false, false, false);
        emit TimelockSet(address(timelock));

        vm.expectEmit(false, false, false, true);
        emit SecureUpgradesToggled(true);

        bytes memory initData = abi.encodeWithSelector(
            MockSecureUpgradeable.initialize.selector,
            admin,
            address(timelock)
        );
        new ERC1967Proxy(address(newImpl), initData);
    }

    // =============================================================================
    // SET TIMELOCK TESTS
    // =============================================================================

    function test_AdminCannotReplaceAnExistingTimelock() public {
        vm.prank(admin);
        vm.expectRevert(CommonErrorLibrary.NotAuthorized.selector);
        secureContract.setTimelock(address(0x999));
        assertEq(address(secureContract.timelock()), address(timelock));
    }

    function test_SetTimelock_Success() public {
        address newTimelock = address(0x999);

        vm.prank(address(timelock));
        vm.expectEmit(true, false, false, false);
        emit TimelockSet(newTimelock);
        secureContract.setTimelock(newTimelock);

        assertEq(address(secureContract.timelock()), newTimelock, "Timelock should be updated");
    }

    function test_SetTimelock_RevertZeroAddress() public {
        vm.prank(address(timelock));
        vm.expectRevert(CommonErrorLibrary.ZeroAddress.selector);
        secureContract.setTimelock(address(0));
    }

    function test_SetTimelock_RevertNotAdmin() public {
        vm.prank(attacker);
        vm.expectRevert();
        secureContract.setTimelock(address(0x999));
    }

    // =============================================================================
    // TOGGLE SECURE UPGRADES TESTS
    // =============================================================================

    function test_ToggleSecureUpgrades_DisableReverts() public {
        // F-5: toggleSecureUpgrades can no longer instant-disable. Allowing it would let
        // a single admin bypass the quorum+delay emergency-disable flow and then call
        // emergencyUpgrade with no timelock. Disabling must use the emergency flow.
        vm.prank(admin);
        vm.expectRevert(CommonErrorLibrary.NotAuthorized.selector);
        secureContract.toggleSecureUpgrades(false);

        assertTrue(secureContract.secureUpgradesEnabled(), "Secure upgrades must remain enabled");

        // While secure upgrades remain enabled (with a timelock set), emergencyUpgrade
        // is unreachable — so the bypass is fully closed.
        vm.prank(upgrader);
        vm.expectRevert(CommonErrorLibrary.NotAuthorized.selector);
        secureContract.emergencyUpgrade(address(implementationV2), "should not work");
    }

    function test_ToggleSecureUpgrades_Enable() public {
        // First disable
        _disableSecureUpgradesWithQuorum();

        // Then enable
        vm.prank(admin);
        vm.expectEmit(false, false, false, true);
        emit SecureUpgradesToggled(true);
        secureContract.toggleSecureUpgrades(true);

        assertTrue(secureContract.secureUpgradesEnabled(), "Secure upgrades should be enabled");
    }

    function test_ToggleSecureUpgrades_RevertNotAdmin() public {
        vm.prank(attacker);
        vm.expectRevert();
        secureContract.toggleSecureUpgrades(false);
    }

    // =============================================================================
    // PROPOSE UPGRADE TESTS
    // =============================================================================

    function test_ProposeUpgrade_Success() public {
        vm.prank(upgrader);
        secureContract.proposeUpgrade(
            address(implementationV2),
            "Upgrade to V2",
            0 // Use default delay
        );

        assertTrue(secureContract.isUpgradePending(address(implementationV2)), "Upgrade should be pending");
    }

    function test_ProposeUpgrade_RevertWhenDisabled() public {
        _disableSecureUpgradesWithQuorum();

        vm.prank(upgrader);
        vm.expectRevert(CommonErrorLibrary.NotActive.selector);
        secureContract.proposeUpgrade(
            address(implementationV2),
            "Upgrade to V2",
            0
        );
    }

    function test_ProposeUpgrade_RevertNoTimelock() public {
        // Deploy a new contract without timelock
        MockSecureUpgradeable newImpl = new MockSecureUpgradeable();
        bytes memory initData = abi.encodeWithSelector(
            MockSecureUpgradeable.initialize.selector,
            admin,
            address(0) // No timelock
        );

        // This will fail during initialization because timelock is not set
        // but secureUpgradesEnabled will be true, so we need to deploy properly first
        ERC1967Proxy proxy = new ERC1967Proxy(address(newImpl), initData);
        MockSecureUpgradeable noTimelockContract = MockSecureUpgradeable(address(proxy));

        // Use startPrank to avoid prank being consumed by view function call
        vm.startPrank(admin);
        bytes32 upgraderRole = noTimelockContract.UPGRADER_ROLE();
        noTimelockContract.grantRole(upgraderRole, upgrader);
        vm.stopPrank();

        vm.prank(upgrader);
        vm.expectRevert(CommonErrorLibrary.ZeroAddress.selector);
        noTimelockContract.proposeUpgrade(
            address(implementationV2),
            "Upgrade to V2",
            0
        );
    }

    function test_ProposeUpgrade_RevertNotUpgrader() public {
        vm.prank(attacker);
        vm.expectRevert();
        secureContract.proposeUpgrade(
            address(implementationV2),
            "Upgrade to V2",
            0
        );
    }

    function test_ProposeUpgrade_WithCustomDelay() public {
        uint256 customDelay = 3 days;

        vm.prank(upgrader);
        secureContract.proposeUpgrade(
            address(implementationV2),
            "Upgrade to V2 with custom delay",
            customDelay
        );

        ITimelockUpgradeable.PendingUpgrade memory upgrade = secureContract.getPendingUpgrade(address(implementationV2));
        assertEq(upgrade.executableAt, upgrade.proposedAt + customDelay, "Custom delay should be applied");
    }

    // =============================================================================
    // EXECUTE UPGRADE TESTS
    // =============================================================================

    function test_ExecuteUpgrade_Success() public {
        // First propose the upgrade through the proper channel
        // Use startPrank to avoid prank being consumed by view function calls
        vm.startPrank(admin);
        bytes32 proposerRole = timelock.UPGRADE_PROPOSER_ROLE();
        timelock.grantRole(proposerRole, admin);

        timelock.proposeUpgrade(address(implementationV2), "Upgrade to V2", 0);

        // Approve with multi-sig (admin is already a signer from initialization)
        timelock.approveUpgrade(address(implementationV2));
        vm.stopPrank();

        vm.prank(signer1);
        timelock.approveUpgrade(address(implementationV2));

        // Wait for timelock
        vm.warp(block.timestamp + 48 hours + 1);
        vm.roll(block.number + 14_401);

        // Execute upgrade - this should work through timelock
        vm.prank(admin);
        timelock.executeUpgrade(address(implementationV2));
    }

    function test_ExecuteUpgrade_RevertNotTimelock() public {
        vm.prank(attacker);
        vm.expectRevert(CommonErrorLibrary.NotAuthorized.selector);
        secureContract.executeUpgrade(address(implementationV2));
    }

    function test_ExecuteUpgrade_RevertZeroAddress() public {
        // Simulate call from timelock
        vm.prank(address(timelock));
        vm.expectRevert(CommonErrorLibrary.ZeroAddress.selector);
        secureContract.executeUpgrade(address(0));
    }

    // =============================================================================
    // EMERGENCY UPGRADE TESTS
    // =============================================================================

    function test_EmergencyUpgrade_SuccessWhenSecureUpgradesDisabled() public {
        // Disable secure upgrades
        _disableSecureUpgradesWithQuorum();

        // Perform emergency upgrade
        vm.prank(upgrader);
        vm.expectEmit(true, true, false, true);
        emit SecureUpgradeAuthorized(address(implementationV2), upgrader, "Emergency upgrade");
        secureContract.emergencyUpgrade(address(implementationV2), "Emergency upgrade");
    }

    function test_EmergencyUpgrade_SuccessWhenNoTimelock() public {
        // Deploy a contract with no timelock set
        MockSecureUpgradeable newImpl = new MockSecureUpgradeable();
        bytes memory initData = abi.encodeWithSelector(
            MockSecureUpgradeable.initialize.selector,
            admin,
            address(0)
        );
        ERC1967Proxy proxy = new ERC1967Proxy(address(newImpl), initData);
        MockSecureUpgradeable noTimelockContract = MockSecureUpgradeable(address(proxy));

        // Use startPrank to avoid prank being consumed by view function call
        vm.startPrank(admin);
        bytes32 upgraderRole = noTimelockContract.UPGRADER_ROLE();
        noTimelockContract.grantRole(upgraderRole, upgrader);
        vm.stopPrank();

        // Perform emergency upgrade - should succeed since no timelock
        vm.prank(upgrader);
        noTimelockContract.emergencyUpgrade(address(implementationV2), "Emergency upgrade");
    }

    function test_EmergencyUpgrade_RevertWhenSecureUpgradesEnabled() public {
        // Secure upgrades are enabled by default with timelock set
        vm.prank(upgrader);
        vm.expectRevert(CommonErrorLibrary.NotAuthorized.selector);
        secureContract.emergencyUpgrade(address(implementationV2), "Emergency upgrade");
    }

    function test_EmergencyUpgrade_RevertNotUpgrader() public {
        _disableSecureUpgradesWithQuorum();

        vm.prank(attacker);
        vm.expectRevert();
        secureContract.emergencyUpgrade(address(implementationV2), "Emergency upgrade");
    }

    // =============================================================================
    // EMERGENCY DISABLE/ENABLE TESTS
    // =============================================================================

    function test_EmergencyDisableSecureUpgrades_Success() public {
        vm.prank(admin);
        secureContract.proposeEmergencyDisableSecureUpgrades();
        uint256 proposalId = secureContract.emergencyDisableProposalId();
        vm.prank(signer1);
        secureContract.approveEmergencyDisableSecureUpgrades();
        vm.warp(block.timestamp + 24 hours + 1);
        vm.roll(block.number + 7_201);
        vm.prank(admin);
        vm.expectEmit(false, false, false, true);
        emit SecureUpgradesToggled(false);
        secureContract.applyEmergencyDisableSecureUpgrades(proposalId);

        assertFalse(secureContract.secureUpgradesEnabled(), "Secure upgrades should be disabled");
    }

    function test_EmergencyDisableSecureUpgrades_RevertNotAdmin() public {
        vm.prank(attacker);
        vm.expectRevert();
        secureContract.proposeEmergencyDisableSecureUpgrades();
    }

    function test_EmergencyDisableSecureUpgrades_RevertWithoutQuorum() public {
        vm.prank(admin);
        secureContract.proposeEmergencyDisableSecureUpgrades();
        uint256 proposalId = secureContract.emergencyDisableProposalId();

        vm.warp(block.timestamp + 24 hours + 1);
        vm.roll(block.number + 7_201);
        vm.prank(admin);
        vm.expectRevert(CommonErrorLibrary.NotAuthorized.selector);
        secureContract.applyEmergencyDisableSecureUpgrades(proposalId);
    }

    function test_EmergencyDisableSecureUpgrades_RevertBeforeDelay() public {
        vm.prank(admin);
        secureContract.proposeEmergencyDisableSecureUpgrades();
        uint256 proposalId = secureContract.emergencyDisableProposalId();
        vm.prank(signer1);
        secureContract.approveEmergencyDisableSecureUpgrades();

        vm.warp(block.timestamp + 24 hours - 1);
        vm.roll(block.number + 7_199);
        vm.prank(admin);
        vm.expectRevert(CommonErrorLibrary.NotActive.selector);
        secureContract.applyEmergencyDisableSecureUpgrades(proposalId);
    }

    function test_EmergencyDisableSecureUpgrades_RevertReplayApply() public {
        uint256 proposalId = _disableSecureUpgradesWithQuorum();

        vm.prank(admin);
        vm.expectRevert(CommonErrorLibrary.NotActive.selector);
        secureContract.applyEmergencyDisableSecureUpgrades(proposalId);
    }

    function test_EnableSecureUpgrades_Success() public {
        // First disable using 2-step pattern
        _disableSecureUpgradesWithQuorum();

        // Then enable
        vm.prank(admin);
        vm.expectEmit(false, false, false, true);
        emit SecureUpgradesToggled(true);
        secureContract.enableSecureUpgrades();

        assertTrue(secureContract.secureUpgradesEnabled(), "Secure upgrades should be enabled");
    }

    function test_EnableSecureUpgrades_RevertNoTimelock() public {
        MockSecureUpgradeable newImpl = new MockSecureUpgradeable();
        bytes memory initData = abi.encodeWithSelector(
            MockSecureUpgradeable.initialize.selector,
            admin,
            address(0)
        );
        ERC1967Proxy proxy = new ERC1967Proxy(address(newImpl), initData);
        MockSecureUpgradeable noTimelockContract = MockSecureUpgradeable(address(proxy));

        vm.prank(admin);
        vm.expectRevert(CommonErrorLibrary.ZeroAddress.selector);
        noTimelockContract.enableSecureUpgrades();
    }

    function test_EnableSecureUpgrades_RevertNotAdmin() public {
        _disableSecureUpgradesWithQuorum();

        vm.prank(attacker);
        vm.expectRevert();
        secureContract.enableSecureUpgrades();
    }

    // =============================================================================
    // VIEW FUNCTIONS TESTS
    // =============================================================================

    function test_IsUpgradePending_True() public {
        vm.prank(upgrader);
        secureContract.proposeUpgrade(address(implementationV2), "Upgrade to V2", 0);

        assertTrue(secureContract.isUpgradePending(address(implementationV2)), "Upgrade should be pending");
    }

    function test_IsUpgradePending_FalseNoTimelock() public {
        MockSecureUpgradeable newImpl = new MockSecureUpgradeable();
        bytes memory initData = abi.encodeWithSelector(
            MockSecureUpgradeable.initialize.selector,
            admin,
            address(0)
        );
        ERC1967Proxy proxy = new ERC1967Proxy(address(newImpl), initData);
        MockSecureUpgradeable noTimelockContract = MockSecureUpgradeable(address(proxy));

        assertFalse(noTimelockContract.isUpgradePending(address(implementationV2)), "Should return false when no timelock");
    }

    function test_IsUpgradePending_FalseNoPending() public view {
        assertFalse(secureContract.isUpgradePending(address(implementationV2)), "Should return false when no pending upgrade");
    }

    function test_GetPendingUpgrade_WithTimelock() public {
        vm.prank(upgrader);
        secureContract.proposeUpgrade(address(implementationV2), "Upgrade to V2", 0);

        ITimelockUpgradeable.PendingUpgrade memory upgrade = secureContract.getPendingUpgrade(address(implementationV2));
        assertEq(upgrade.implementation, address(implementationV2), "Implementation should match");
        assertEq(upgrade.description, "Upgrade to V2", "Description should match");
        assertEq(upgrade.proposer, address(secureContract), "Proposer should be the contract");
    }

    function test_GetPendingUpgrade_NoTimelock() public {
        MockSecureUpgradeable newImpl = new MockSecureUpgradeable();
        bytes memory initData = abi.encodeWithSelector(
            MockSecureUpgradeable.initialize.selector,
            admin,
            address(0)
        );
        ERC1967Proxy proxy = new ERC1967Proxy(address(newImpl), initData);
        MockSecureUpgradeable noTimelockContract = MockSecureUpgradeable(address(proxy));

        ITimelockUpgradeable.PendingUpgrade memory upgrade = noTimelockContract.getPendingUpgrade(address(implementationV2));
        assertEq(upgrade.implementation, address(0), "Implementation should be zero");
    }

    function test_CanExecuteUpgrade_True() public {
        // Setup: propose and approve upgrade
        vm.prank(upgrader);
        secureContract.proposeUpgrade(address(implementationV2), "Upgrade to V2", 0);

        // Approve with multi-sig
        vm.prank(admin);
        timelock.approveUpgrade(address(implementationV2));

        vm.prank(signer1);
        timelock.approveUpgrade(address(implementationV2));

        // Wait for timelock
        vm.warp(block.timestamp + 48 hours + 1);
        vm.roll(block.number + 14_401);

        assertTrue(secureContract.canExecuteUpgrade(address(implementationV2)), "Should be executable");
    }

    function test_CanExecuteUpgrade_FalseNoTimelock() public {
        MockSecureUpgradeable newImpl = new MockSecureUpgradeable();
        bytes memory initData = abi.encodeWithSelector(
            MockSecureUpgradeable.initialize.selector,
            admin,
            address(0)
        );
        ERC1967Proxy proxy = new ERC1967Proxy(address(newImpl), initData);
        MockSecureUpgradeable noTimelockContract = MockSecureUpgradeable(address(proxy));

        assertFalse(noTimelockContract.canExecuteUpgrade(address(implementationV2)), "Should return false when no timelock");
    }

    function test_GetUpgradeSecurityStatus() public view {
        (address timelockAddress, bool enabled, bool hasTimelock) = secureContract.getUpgradeSecurityStatus();

        assertEq(timelockAddress, address(timelock), "Timelock address should match");
        assertTrue(enabled, "Secure upgrades should be enabled");
        assertTrue(hasTimelock, "Should have timelock");
    }

    function test_GetUpgradeSecurityStatus_NoTimelock() public {
        MockSecureUpgradeable newImpl = new MockSecureUpgradeable();
        bytes memory initData = abi.encodeWithSelector(
            MockSecureUpgradeable.initialize.selector,
            admin,
            address(0)
        );
        ERC1967Proxy proxy = new ERC1967Proxy(address(newImpl), initData);
        MockSecureUpgradeable noTimelockContract = MockSecureUpgradeable(address(proxy));

        (address timelockAddress, bool enabled, bool hasTimelock) = noTimelockContract.getUpgradeSecurityStatus();

        assertEq(timelockAddress, address(0), "Timelock address should be zero");
        assertTrue(enabled, "Secure upgrades should be enabled by default");
        assertFalse(hasTimelock, "Should not have timelock");
    }

    // =============================================================================
    // SECURITY TESTS
    // =============================================================================

    function test_Security_CannotBypassTimelockWithDirectUpgrade() public {
        // Try to call upgradeToAndCall directly - should be blocked by _authorizeUpgrade
        // This test verifies that the contract correctly blocks unauthorized upgrade attempts

        vm.prank(attacker);
        vm.expectRevert(CommonErrorLibrary.NotAuthorized.selector);
        secureContract.upgradeToAndCall(address(implementationV2), "");
    }

    function test_Security_UpgraderCannotDirectlyUpgradeWithSecureEnabled() public {
        // Even the upgrader cannot directly upgrade when secure upgrades are enabled
        vm.prank(upgrader);
        vm.expectRevert(CommonErrorLibrary.NotAuthorized.selector);
        secureContract.upgradeToAndCall(address(implementationV2), "");
    }

    function test_Security_AdminCannotDirectlyUpgradeWithSecureEnabled() public {
        // Even the admin cannot directly upgrade when secure upgrades are enabled
        vm.prank(admin);
        vm.expectRevert(CommonErrorLibrary.NotAuthorized.selector);
        secureContract.upgradeToAndCall(address(implementationV2), "");
    }

    function test_Security_UpgraderCanDirectlyUpgradeWhenSecureDisabled() public {
        // Disable secure upgrades
        _disableSecureUpgradesWithQuorum();

        // Now upgrader can upgrade directly
        vm.prank(upgrader);
        secureContract.upgradeToAndCall(address(implementationV2), "");
    }

    function test_Security_NonUpgraderCannotUpgradeEvenWhenSecureDisabled() public {
        // Disable secure upgrades
        _disableSecureUpgradesWithQuorum();

        // Attacker still cannot upgrade
        vm.prank(attacker);
        vm.expectRevert(CommonErrorLibrary.NotAuthorized.selector);
        secureContract.upgradeToAndCall(address(implementationV2), "");
    }

    function test_Security_CannotUpgradeToZeroAddress() public {
        _disableSecureUpgradesWithQuorum();

        vm.prank(upgrader);
        vm.expectRevert(CommonErrorLibrary.ZeroAddress.selector);
        secureContract.upgradeToAndCall(address(0), "");
    }

    // =============================================================================
    // FULL UPGRADE FLOW TEST
    // =============================================================================

    function test_FullUpgradeFlow_ThroughTimelock() public {
        // Step 1: Propose upgrade
        vm.prank(upgrader);
        secureContract.proposeUpgrade(address(implementationV2), "Upgrade to V2", 0);

        // Verify pending
        assertTrue(secureContract.isUpgradePending(address(implementationV2)), "Upgrade should be pending");

        // Step 2: Multi-sig approval
        vm.prank(admin);
        timelock.approveUpgrade(address(implementationV2));

        vm.prank(signer1);
        timelock.approveUpgrade(address(implementationV2));

        // Step 3: Wait for timelock
        vm.warp(block.timestamp + 48 hours + 1);
        vm.roll(block.number + 14_401);

        // Verify can execute
        assertTrue(secureContract.canExecuteUpgrade(address(implementationV2)), "Should be executable");

        // Step 4: Execute upgrade
        vm.prank(admin);
        timelock.executeUpgrade(address(implementationV2));
    }

    function test_FullUpgradeFlow_EmergencyPath() public {
        // Verify initial version
        assertEq(secureContract.getVersion(), 1, "Should start at version 1");

        // Step 1: Disable secure upgrades (emergency) using 2-step pattern
        _disableSecureUpgradesWithQuorum();

        // Step 2: Perform emergency upgrade
        vm.prank(upgrader);
        secureContract.emergencyUpgrade(address(implementationV2), "Emergency security patch");

        // Note: After upgrade, the proxy points to V2 but state is preserved
        // The version getter would need to be re-initialized to show V2
    }

    // =============================================================================
    // PROTOCOL TIME
    // =============================================================================

    /**
     * @notice A timelock that cannot answer currentTime() must not be probed
     * @dev Regression: the live timelock is a stock OpenZeppelin TimelockController with no
     *      currentTime(). The old _protocolTime() called it anyway and swallowed the revert,
     *      burning gas and flagging every healthy transaction as errored on explorers.
     */
    function test_ProtocolTime_StockTimelockIsNotProbed() public {
        MockTimelockWithoutCurrentTime stockTimelock = new MockTimelockWithoutCurrentTime();
        vm.prank(address(timelock));
        secureContract.setTimelock(address(stockTimelock));

        vm.startStateDiffRecording();
        vm.prank(admin);
        secureContract.proposeEmergencyDisableSecureUpgrades();
        VmSafe.AccountAccess[] memory accesses = vm.stopAndReturnStateDiff();
        for (uint256 i; i < accesses.length; ++i) {
            assertFalse(
                accesses[i].account == address(stockTimelock)
                    && accesses[i].kind == VmSafe.AccountAccessKind.StaticCall,
                "protocol time must not probe the stock timelock, even if the revert is caught"
            );
        }

        assertEq(
            secureContract.emergencyDisablePendingAt(),
            block.timestamp + secureContract.EMERGENCY_DISABLE_DELAY(),
            "protocol time must come from block.timestamp, not the timelock"
        );
    }

    /**
     * @notice The base _protocolTime() must never read the timelock, even when it answers
     * @dev The timelock is an upgrade authority, not a time source. A timelock reporting a
     *      different time must have no influence on protocol timing.
     */
    function test_ProtocolTime_DoesNotReadTheTimelock() public {
        MockLyingTimelock lyingTimelock = new MockLyingTimelock();
        vm.prank(address(timelock));
        secureContract.setTimelock(address(lyingTimelock));

        vm.prank(admin);
        secureContract.proposeEmergencyDisableSecureUpgrades();

        assertEq(
            secureContract.emergencyDisablePendingAt(),
            block.timestamp + secureContract.EMERGENCY_DISABLE_DELAY(),
            "timelock time must be ignored"
        );
        assertTrue(
            secureContract.emergencyDisablePendingAt()
                != lyingTimelock.currentTime() + secureContract.EMERGENCY_DISABLE_DELAY(),
            "timelock time must not leak into protocol timing"
        );
    }

    /**
     * @notice Contracts owning a TimeProvider override _protocolTime() and read it directly
     * @dev Mirrors UserPool, HedgerPool, QTIToken and stQEUROToken.
     */
    function test_ProtocolTime_OverrideReadsTimeProvider() public {
        MockSecureUpgradeableWithTimeProvider impl =
            new MockSecureUpgradeableWithTimeProvider(timeProvider);
        bytes memory initData = abi.encodeWithSelector(
            MockSecureUpgradeableWithTimeProvider.initialize.selector,
            admin,
            address(timelock)
        );
        MockSecureUpgradeableWithTimeProvider withProvider =
            MockSecureUpgradeableWithTimeProvider(address(new ERC1967Proxy(address(impl), initData)));

        int256 offset = 2 hours;
        vm.prank(admin);
        timeProvider.setTimeOffset(offset, "regression test");

        vm.prank(admin);
        withProvider.proposeEmergencyDisableSecureUpgrades();

        assertEq(
            withProvider.emergencyDisablePendingAt(),
            timeProvider.currentTime() + withProvider.EMERGENCY_DISABLE_DELAY(),
            "override must use the contract's own TimeProvider"
        );
        assertEq(
            withProvider.emergencyDisablePendingAt(),
            block.timestamp + uint256(offset) + withProvider.EMERGENCY_DISABLE_DELAY(),
            "TimeProvider offset must be reflected"
        );
    }
}

/**
 * @title MockTimelockWithoutCurrentTime
 * @notice Stand-in for a stock OpenZeppelin TimelockController: it has no currentTime()
 * @dev Any call to currentTime() reverts, exactly as the live Base timelock does.
 */
contract MockTimelockWithoutCurrentTime {
    function getMinDelay() external pure returns (uint256) {
        return 43200;
    }
}

/**
 * @title MockLyingTimelock
 * @notice Timelock that answers currentTime() with a value far from block.timestamp
 * @dev Used to prove the base _protocolTime() never consults the timelock.
 */
contract MockLyingTimelock {
    function currentTime() external view returns (uint256) {
        return block.timestamp + 1 days;
    }
}

/**
 * @title MockSecureUpgradeableWithTimeProvider
 * @notice Concrete SecureUpgradeable that owns a TimeProvider and overrides _protocolTime()
 * @dev Mirrors UserPool, HedgerPool, QTIToken and stQEUROToken.
 */
contract MockSecureUpgradeableWithTimeProvider is SecureUpgradeable {
    TimeProvider public immutable TIME_PROVIDER;

    /// @custom:oz-upgrades-unsafe-allow constructor
    constructor(TimeProvider _TIME_PROVIDER) {
        TIME_PROVIDER = _TIME_PROVIDER;
        _disableInitializers();
    }

    function initialize(address admin_, address _timelock) external initializer {
        __SecureUpgradeable_init(_timelock);
        _grantRole(DEFAULT_ADMIN_ROLE, admin_);
        _grantRole(UPGRADER_ROLE, admin_);
    }

    function _protocolTime() internal view override returns (uint256) {
        return TIME_PROVIDER.currentTime();
    }


}
