// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

/**
 * @title VaultErrorLibrary
 * @notice Vault-specific errors for QuantillonVault and related operations
 *
 * @dev Main characteristics:
 *      - Errors specific to vault operations
 *      - Fee validation errors
 *
 * @author Quantillon Protocol - Nicolas Bellengé - @chewbaccoin
 * @custom:security-contact team@quantillon.money
 */
library VaultErrorLibrary {
    /// @notice Library version (semver); see deployments/{chainId}/versions.json for provenance.
    string internal constant VERSION = "1.0.0";

    // Additional Vault Errors
    error FeeTooHigh();
}
