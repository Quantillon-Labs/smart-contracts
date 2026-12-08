# HedgerPoolErrorLibrary
[Git Source](https://github.com/Quantillon-Labs/smart-contracts/blob/083874330beb67c980851f48832ef5faa68973d3/src/libraries/HedgerPoolErrorLibrary.sol)

**Title:**
HedgerPoolErrorLibrary

**Author:**
Quantillon Protocol - Nicolas Bellengé - @chewbaccoin

HedgerPool-specific errors for Quantillon Protocol

Main characteristics:
- Errors specific to HedgerPool operations
- Trading position management errors
- Liquidation system errors
- Margin and leverage validation errors

**Note:**
security-contact: team@quantillon.money


## Constants
### VERSION
Library version (semver); see deployments/{chainId}/versions.json for provenance.


```solidity
string internal constant VERSION = "1.0.0"
```


## Errors
### FlashLoanAttackDetected

```solidity
error FlashLoanAttackDetected();
```

### InvalidPosition

```solidity
error InvalidPosition();
```

### InvalidHedger

```solidity
error InvalidHedger();
```

### OnlyVault

```solidity
error OnlyVault();
```

### RewardOverflow

```solidity
error RewardOverflow();
```

### InsufficientMargin

```solidity
error InsufficientMargin();
```

### MarginExceedsMaximum

```solidity
error MarginExceedsMaximum();
```

### PositionSizeExceedsMaximum

```solidity
error PositionSizeExceedsMaximum();
```

### EntryPriceExceedsMaximum

```solidity
error EntryPriceExceedsMaximum();
```

### LeverageExceedsMaximum

```solidity
error LeverageExceedsMaximum();
```

### TimestampOverflow

```solidity
error TimestampOverflow();
```

### TotalMarginExceedsMaximum

```solidity
error TotalMarginExceedsMaximum();
```

### TotalExposureExceedsMaximum

```solidity
error TotalExposureExceedsMaximum();
```

### NewMarginExceedsMaximum

```solidity
error NewMarginExceedsMaximum();
```

### InvalidLeverage

```solidity
error InvalidLeverage();
```

### LeverageTooHigh

```solidity
error LeverageTooHigh();
```

### MarginRatioTooLow

```solidity
error MarginRatioTooLow();
```

### MarginRatioTooHigh

```solidity
error MarginRatioTooHigh();
```

### PositionOwnerMismatch

```solidity
error PositionOwnerMismatch();
```

### PositionClosureRestricted

```solidity
error PositionClosureRestricted();
```

### InsufficientHedgerCapacity

```solidity
error InsufficientHedgerCapacity();
```

### NoActiveHedgerLiquidity

```solidity
error NoActiveHedgerLiquidity();
```

### HedgerHasActivePosition

```solidity
error HedgerHasActivePosition();
```

### MinHoldPeriodNotElapsed

```solidity
error MinHoldPeriodNotElapsed();
```
