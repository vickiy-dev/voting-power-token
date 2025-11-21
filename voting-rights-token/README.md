# Delegatable Governance Token

A fungible governance token smart contract for the Stacks blockchain implementing vote delegation, historical checkpoint tracking, and comprehensive token management features.

## Overview

This contract provides a full-featured governance token with SIP-010 compliance, enabling token holders to delegate their voting power, track historical voting weights, and manage token operations including transfers, allowances, minting, and burning.

## Features

### Core Token Functionality
- Standard fungible token operations (transfer, mint, burn)
- Configurable token metadata (name, symbol, decimals, URI)
- Spending allowances for delegated transfers
- Pausable contract operations for emergency scenarios

### Governance Features
- Vote delegation to any principal
- Historical voting power tracking via checkpoints
- Block-height-based vote weight queries
- Automatic voting power updates on token transfers
- Self-delegation by default for new token holders

### Security Features
- Comprehensive input validation
- Authorization checks on privileged operations
- Protection against zero-address operations
- Emergency withdrawal mechanism when paused
- Overflow protection with maximum supply limits

## Contract Constants

### Error Codes
- `ERR-UNAUTHORIZED-ACCESS (u100)`: Caller lacks permission for operation
- `ERR-INSUFFICIENT-BALANCE (u101)`: Insufficient token balance
- `ERR-INVALID-AMOUNT (u102)`: Invalid amount specified
- `ERR-ALREADY-DELEGATED (u103)`: Already delegated to specified address
- `ERR-SELF-DELEGATION (u104)`: Cannot delegate to self
- `ERR-INVALID-RECIPIENT (u105)`: Invalid recipient address
- `ERR-INVALID-SPENDER (u106)`: Invalid spender address
- `ERR-INSUFFICIENT-ALLOWANCE (u107)`: Insufficient spending allowance
- `ERR-INVALID-BLOCK (u108)`: Invalid block height
- `ERR-CONTRACT-PAUSED (u999)`: Contract operations are paused
- `ERR-INVALID-INPUT (u109)`: Invalid input parameters

### Configuration
- `max-decimals-allowed`: u18
- `max-token-supply`: u340282366920938463463374607431768211455
- `zero-address`: SP000000000000000000002Q6VF78

## Data Structures

### Maps
- `voting-power-delegates`: Maps account to their current delegate
- `delegated-vote-count`: Tracks total votes delegated to each principal
- `voting-power-checkpoints`: Historical voting power records
- `checkpoint-count`: Number of checkpoints per account
- `transfer-allowances`: Approved spending amounts between accounts

### Variables
- `governance-token-name`: Token name (string-ascii 32)
- `governance-token-symbol`: Token symbol (string-ascii 10)
- `governance-token-decimals`: Decimal places (uint)
- `governance-token-metadata-uri`: Optional metadata URI
- `contract-is-paused`: Contract pause state

## Read-Only Functions

### Token Information
```clarity
(get-name)
(get-symbol)
(get-decimals)
(get-total-supply)
(get-token-uri)
(get-balance (account-address principal))
```

### Governance Queries
```clarity
(get-delegate (account-address principal))
(get-current-votes (account-address principal))
(get-prior-votes (account-address principal) (target-block-height uint))
(has-delegated (account-address principal))
```

### Checkpoint Management
```clarity
(get-num-checkpoints (account-address principal))
(get-checkpoint (account-address principal) (checkpoint-index uint))
```

### Allowance and Status
```clarity
(get-allowance (token-owner principal) (approved-spender principal))
(is-paused)
```

### Aggregate Information
```clarity
(get-account-info (account-address principal))
(get-contract-info)
```

## Public Functions

### Initialization
```clarity
(initialize (initial-token-supply uint)
           (token-name (string-ascii 32))
           (token-symbol (string-ascii 10))
           (token-decimals uint)
           (metadata-uri (optional (string-utf8 256))))
```
Initializes the token with metadata and mints initial supply to deployer. Can only be called once by contract deployer.

### Token Transfers
```clarity
(transfer (transfer-amount uint)
         (sender-address principal)
         (recipient-address principal)
         (transfer-memo (optional (buff 34))))
```
Transfers tokens from sender to recipient. Updates voting power for both parties' delegates.

```clarity
(transfer-from (sender-address principal)
              (recipient-address principal)
              (transfer-amount uint)
              (transfer-memo (optional (buff 34))))
```
Transfers tokens using approved allowance. Caller must have sufficient allowance from sender.

### Allowance Management
```clarity
(approve (approved-spender principal) (allowance-amount uint))
```
Approves spender to transfer up to allowance-amount tokens on behalf of caller.

### Vote Delegation
```clarity
(delegate (delegatee-address principal))
```
Delegates voting power to specified address. Updates checkpoints for both old and new delegates.

### Minting and Burning
```clarity
(mint (recipient-address principal) (mint-amount uint))
```
Mints new tokens to recipient. Only callable by contract deployer. Updates recipient's delegate voting power.

```clarity
(burn (burn-amount uint))
```
Burns tokens from caller's balance. Updates caller's delegate voting power.

### Administrative Functions
```clarity
(pause)
(unpause)
(set-token-uri (new-metadata-uri (optional (string-utf8 256))))
(emergency-withdraw (withdrawal-amount uint) (recipient-address principal))
```
Administrative functions restricted to contract deployer. Emergency withdrawal only works when contract is paused.

## Voting Mechanism

### Delegation Process
1. Token holders can delegate their voting power to any principal
2. By default, accounts delegate to themselves upon receiving tokens
3. Delegating transfers all voting weight to the delegatee
4. Cannot delegate to self explicitly (already self-delegated by default)

### Checkpoint System
- Every voting power change creates a new checkpoint
- Checkpoints record block height and vote weight
- Historical voting power can be queried at any past block height
- Checkpoints are created on: transfers, delegation, minting, burning

### Vote Weight Calculation
- An account's voting power equals the sum of all tokens delegated to it
- Vote weight includes the account's own tokens (if self-delegated)
- Historical vote weight is retrieved from checkpoints at specific block heights